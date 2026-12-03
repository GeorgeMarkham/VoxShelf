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

    static func cacheDetail(_ detail: BookDetail, root: URL) {
        let url = bookDirectory(root: root, bookId: detail.id).appendingPathComponent("detail.json")
        if let data = try? JSONEncoder().encode(detail) {
            try? data.write(to: url, options: .atomic)
        }
    }

    static func cachedDetail(root: URL, bookId: String) -> BookDetail? {
        let url = bookDirectory(root: root, bookId: bookId).appendingPathComponent("detail.json")
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(BookDetail.self, from: data)
    }
}
