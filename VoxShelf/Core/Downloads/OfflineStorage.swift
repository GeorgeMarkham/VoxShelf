import Foundation

nonisolated enum OfflineStorage {
    static func defaultRoot() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base
    }

    static func bookDirectory(root: URL, bookId: String) -> URL {
        root.appendingPathComponent("OfflineAudiobooks", isDirectory: true)
            .appendingPathComponent(bookId, isDirectory: true)
    }

    static func relativePath(bookId: String, sectionIndex: Int) -> String {
        "OfflineAudiobooks/\(bookId)/chapter_\(sectionIndex).mp3"
    }
}
