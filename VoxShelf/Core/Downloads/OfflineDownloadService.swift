import Foundation
import Observation

@MainActor @Observable
final class OfflineDownloadService {
    @ObservationIgnored let storageRoot: URL
    @ObservationIgnored private let client: FileDownloadClientProtocol
    @ObservationIgnored private let library: LibraryStore
    @ObservationIgnored private let files: OfflineFileStore
    private static let countsKey = "VoxShelf.expectedChapterCounts"
    @ObservationIgnored private var tasks: [String: Task<Void, Never>] = [:]

    private(set) var states: [String: DownloadState] = [:]

    init(
        storageRoot: URL,
        client: FileDownloadClientProtocol,
        library: LibraryStore
    ) {
        self.storageRoot = storageRoot
        self.client = client
        self.library = library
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

    func state(for bookId: String) async -> DownloadState {
        if let current = states[bookId] { return current }
        let records = await library.downloadedChapters(for: bookId)
        guard !records.isEmpty else { return .notDownloaded }
        if let expected = Self.expectedCount(for: bookId), records.count < expected {
            return .notDownloaded
        }
        let paths = Dictionary(uniqueKeysWithValues: records.map { ($0.sectionIndex, $0.relativeFilePath) })
        let existing = await files.existingChapterIndexes(paths: paths)
        guard existing.count == records.count else { return .notDownloaded }
        let bytes = records.reduce(Int64(0)) { $0 + $1.fileBytes }
        return .downloaded(chapterCount: records.count, totalBytes: bytes)
    }

    func isChapterDownloaded(bookId: String, sectionIndex: Int) async -> Bool {
        guard let record = await library.downloadedChapter(bookId: bookId, sectionIndex: sectionIndex) else { return false }
        return await files.existingChapterIndexes(paths: [sectionIndex: record.relativeFilePath]).contains(sectionIndex)
    }

    /// One async database fetch and one off-main disk check for all chapter rows.
    func downloadedIndexes(bookId: String) async -> Set<Int> {
        let records = await library.downloadedChapters(for: bookId)
        let paths = Dictionary(uniqueKeysWithValues: records.map { ($0.sectionIndex, $0.relativeFilePath) })
        return await files.existingChapterIndexes(paths: paths)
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
        Self.setExpectedCount(nil, for: bookId)
        states[bookId] = .notDownloaded
        let library = library
        let files = files
        Task { @MainActor in
            await library.removeDownloadedChapters(for: bookId)
            await files.removeBook(bookId: bookId)
        }
    }

    @concurrent
    private static func encodeDetail(_ detail: BookDetail) async -> Data? {
        try? JSONEncoder().encode(detail)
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
        if let data = await Self.encodeDetail(detail) {
            await files.writeDetail(data, bookId: bookId)
        }

        for (position, entry) in chapters.enumerated() {
            let index = entry.0
            let remote = entry.1
            if Task.isCancelled { return }
            if !(await isChapterDownloaded(bookId: bookId, sectionIndex: index)) {
                do {
                    let temp = try await client.downloadFile(from: remote)
                    if Task.isCancelled {
                        let store = files
                        Task { await store.discard(temp) }
                        return
                    }
                    let relative = OfflineStorage.relativePath(bookId: bookId, sectionIndex: index)
                    let size = try await files.install(temp: temp, bookId: bookId, sectionIndex: index)
                    if Task.isCancelled { return }
                    await library.recordDownloadedChapter(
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
