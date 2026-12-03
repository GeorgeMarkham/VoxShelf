import Foundation
import Observation

@MainActor @Observable
final class OfflineDownloadService {
    @ObservationIgnored let storageRoot: URL
    @ObservationIgnored private let client: FileDownloadClientProtocol
    @ObservationIgnored private let library: LibraryStore
    @ObservationIgnored private let fileManager: FileManager
    @ObservationIgnored private let files: OfflineFileStore
    private static let countsKey = "VoxShelf.expectedChapterCounts"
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
        self.files = OfflineFileStore(root: storageRoot)
    }

    private static func expectedCount(for bookId: String) -> Int? {
        let counts = UserDefaults.standard.dictionary(forKey: countsKey) as? [String: Int]
        return counts?[bookId]
    }

    private static func setExpectedCount(_ count: Int?, for bookId: String) {
        var counts = (UserDefaults.standard.dictionary(forKey: countsKey) as? [String: Int]) ?? [:]
        counts[bookId] = count
        UserDefaults.standard.set(counts, forKey: countsKey)
    }

    func state(for bookId: String) -> DownloadState {
        if let current = states[bookId] { return current }
        _ = library.revision
        let records = library.downloadedChapters(for: bookId)
        guard !records.isEmpty else { return .notDownloaded }
        if let expected = Self.expectedCount(for: bookId), records.count < expected {
            return .notDownloaded
        }
        let bytes = records.reduce(Int64(0)) { $0 + $1.fileBytes }
        return .downloaded(chapterCount: records.count, totalBytes: bytes)
    }

    func isChapterDownloaded(bookId: String, sectionIndex: Int) -> Bool {
        _ = library.revision
        guard let record = library.downloadedChapter(bookId: bookId, sectionIndex: sectionIndex) else { return false }
        return fileManager.fileExists(atPath: storageRoot.appendingPathComponent(record.relativeFilePath).path)
    }

    /// One fetch for the whole book instead of one per chapter row.
    func downloadedIndexes(bookId: String) -> Set<Int> {
        _ = library.revision
        var result = Set<Int>()
        for record in library.downloadedChapters(for: bookId) {
            let path = storageRoot.appendingPathComponent(record.relativeFilePath).path
            if fileManager.fileExists(atPath: path) { result.insert(record.sectionIndex) }
        }
        return result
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
        library.removeDownloadedChapters(for: bookId)
        Self.setExpectedCount(nil, for: bookId)
        states[bookId] = .notDownloaded
        let store = files
        Task { await store.removeBook(bookId: bookId) }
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

        Self.setExpectedCount(chapters.count, for: bookId)
        await files.prepareDirectory(bookId: bookId)
        if let data = try? JSONEncoder().encode(detail) {
            await files.writeDetail(data, bookId: bookId)
        }

        for (position, entry) in chapters.enumerated() {
            let index = entry.0
            let remote = entry.1
            if Task.isCancelled { return }
            if !isChapterDownloaded(bookId: bookId, sectionIndex: index) {
                do {
                    let temp = try await client.downloadFile(from: remote)
                    if Task.isCancelled {
                        try? fileManager.removeItem(at: temp)
                        return
                    }
                    let relative = OfflineStorage.relativePath(bookId: bookId, sectionIndex: index)
                    let size = try await files.install(temp: temp, bookId: bookId, sectionIndex: index)
                    if Task.isCancelled { return }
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
