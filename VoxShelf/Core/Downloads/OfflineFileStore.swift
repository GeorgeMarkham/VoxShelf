import Foundation

/// Owns all disk I/O for offline audiobooks so file work never blocks the main actor.
/// Works with plain `Data` / `URL` values so no model types cross the isolation boundary.
actor OfflineFileStore {
    private let root: URL

    init(root: URL) {
        self.root = root
    }

    func prepareDirectory(bookId: String) {
        let manager = FileManager.default
        var directory = OfflineStorage.bookDirectory(root: root, bookId: bookId)
        try? manager.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? directory.setResourceValues(values)
    }

    /// Moves a downloaded temp file into place and returns its size in bytes.
    func install(temp: URL, bookId: String, sectionIndex: Int) throws -> Int64 {
        let manager = FileManager.default
        let relative = OfflineStorage.relativePath(bookId: bookId, sectionIndex: sectionIndex)
        let destination = root.appendingPathComponent(relative)
        do {
            try manager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? manager.removeItem(at: destination)
            try manager.moveItem(at: temp, to: destination)
        } catch {
            // Don't leak the downloaded temp file (e.g. disk full).
            try? manager.removeItem(at: temp)
            throw error
        }
        let attributes = try? manager.attributesOfItem(atPath: destination.path)
        return (attributes?[.size] as? NSNumber)?.int64Value ?? 0
    }

    func discard(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }

    func existingChapterIndexes(paths: [Int: String]) -> Set<Int> {
        let manager = FileManager.default
        return Set(paths.compactMap { index, relativePath in
            let url = root.appendingPathComponent(relativePath)
            return manager.fileExists(atPath: url.path) ? index : nil
        })
    }

    func removeBook(bookId: String) {
        try? FileManager.default.removeItem(at: OfflineStorage.bookDirectory(root: root, bookId: bookId))
    }

    func writeDetail(_ data: Data, bookId: String) {
        let url = OfflineStorage.bookDirectory(root: root, bookId: bookId).appendingPathComponent("detail.json")
        try? data.write(to: url, options: .atomic)
    }

    func readDetail(bookId: String) -> Data? {
        let url = OfflineStorage.bookDirectory(root: root, bookId: bookId).appendingPathComponent("detail.json")
        return try? Data(contentsOf: url)
    }
}
