import Foundation
import Observation

@MainActor @Observable
final class OfflineDownloadService {
    @ObservationIgnored let storageRoot: URL
    @ObservationIgnored private let client: FileDownloadClientProtocol
    @ObservationIgnored private let library: LibraryStore
    @ObservationIgnored private let fileManager: FileManager
    @ObservationIgnored private var tasks: [String: Task<Void, Never>] = [:]

    private(set) var states: [String: DownloadState] = [:]

    init(
        storageRoot: URL,
        client: FileDownloadClientProtocol,
        library: LibraryStore,
        fileManager: FileManager = .default
    ) {
        self.storageRoot = storageRoot
        self.client = client
        self.library = library
        self.fileManager = fileManager
    }

    func state(for bookId: String) -> DownloadState {
        if let current = states[bookId] { return current }
        _ = library.revision
        let records = library.downloadedChapters(for: bookId)
        guard !records.isEmpty else { return .notDownloaded }
        if let detail = OfflineStorage.cachedDetail(root: storageRoot, bookId: bookId) {
            let expected = detail.sections.filter { $0.streamURL != nil }.count
            if records.count < expected { return .notDownloaded }
        }
        let bytes = records.reduce(Int64(0)) { $0 + $1.fileBytes }
        return .downloaded(chapterCount: records.count, totalBytes: bytes)
    }

    func isChapterDownloaded(bookId: String, sectionIndex: Int) -> Bool {
        _ = library.revision
        guard let record = library.downloadedChapter(bookId: bookId, sectionIndex: sectionIndex) else { return false }
        return fileManager.fileExists(atPath: storageRoot.appendingPathComponent(record.relativeFilePath).path)
    }

    func downloadBook(_ detail: BookDetail) {
        let bookId = detail.id
        guard tasks[bookId] == nil else { return }
        states[bookId] = .downloading(progress: 0)
        tasks[bookId] = Task { [weak self] in
            await self?.run(detail)
        }
    }

    func cancelDownload(bookId: String) {
        tasks[bookId]?.cancel()
        tasks[bookId] = nil
        states[bookId] = .notDownloaded
    }

    func deleteDownload(bookId: String) {
        cancelDownload(bookId: bookId)
        try? fileManager.removeItem(at: OfflineStorage.bookDirectory(root: storageRoot, bookId: bookId))
        library.removeDownloadedChapters(for: bookId)
        states[bookId] = .notDownloaded
    }

    private func run(_ detail: BookDetail) async {
        let bookId = detail.id
        var chapters: [(Int, URL)] = []
        for (index, section) in detail.sections.enumerated() {
            if let url = section.streamURL { chapters.append((index, url)) }
        }
        guard !chapters.isEmpty else {
            states[bookId] = .failed(reason: "This book has no downloadable chapters.")
            tasks[bookId] = nil
            return
        }

        let directory = OfflineStorage.bookDirectory(root: storageRoot, bookId: bookId)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        var excludeValues = URLResourceValues()
        excludeValues.isExcludedFromBackup = true
        var mutableDirectory = directory
        try? mutableDirectory.setResourceValues(excludeValues)
        OfflineStorage.cacheDetail(detail, root: storageRoot)

        for (position, entry) in chapters.enumerated() {
            let index = entry.0
            let remote = entry.1
            if Task.isCancelled { return }
            if !isChapterDownloaded(bookId: bookId, sectionIndex: index) {
                do {
                    let temp = try await client.downloadFile(from: remote)
                    let relative = OfflineStorage.relativePath(bookId: bookId, sectionIndex: index)
                    let destination = storageRoot.appendingPathComponent(relative)
                    try? fileManager.removeItem(at: destination)
                    try fileManager.moveItem(at: temp, to: destination)
                    let attributes = try? fileManager.attributesOfItem(atPath: destination.path)
                    let size = (attributes?[.size] as? NSNumber)?.int64Value ?? 0
                    library.recordDownloadedChapter(
                        bookId: bookId,
                        bookTitle: detail.title,
                        sectionIndex: index,
                        relativeFilePath: relative,
                        fileBytes: size
                    )
                } catch {
                    if Task.isCancelled { return }
                    states[bookId] = .failed(reason: "Couldn't download chapter \(index + 1). Check your connection and try again.")
                    tasks[bookId] = nil
                    return
                }
            }
            if Task.isCancelled { return }
            states[bookId] = .downloading(progress: Double(position + 1) / Double(chapters.count))
        }

        tasks[bookId] = nil
        states[bookId] = nil
    }
}
