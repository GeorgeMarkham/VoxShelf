import Foundation

/// Remembers cover image URLs by book id so views that only know an id
/// (Home, mini-player, saved books) can still show cover art.
nonisolated final class CoverCache: @unchecked Sendable {
    static let shared = CoverCache()

    private let lock = NSLock()
    private let defaultsKey = "coverURLs.v1"
    // bookId -> [thumbnail, full]; empty string means unavailable.
    private var entries: [String: [String]]

    private init() {
        entries = (UserDefaults.standard.dictionary(forKey: defaultsKey) as? [String: [String]]) ?? [:]
    }

    func register(_ items: [(id: String, thumbnail: URL?, full: URL?)]) {
        var snapshot: [String: [String]]?
        lock.lock()
        var changed = false
        for item in items where !item.id.isEmpty {
            guard item.thumbnail != nil || item.full != nil else { continue }
            let value: [String] = [item.thumbnail?.absoluteString ?? "", item.full?.absoluteString ?? ""]
            if entries[item.id] != value {
                entries[item.id] = value
                changed = true
            }
        }
        if changed { snapshot = entries }
        lock.unlock()
        if let snapshot {
            UserDefaults.standard.set(snapshot, forKey: defaultsKey)
        }
    }

    func url(for id: String, preferFull: Bool) -> URL? {
        if id.hasPrefix(AudiobookImporter.idPrefix) {
            let file = OfflineStorage.bookDirectory(root: OfflineStorage.defaultRoot(), bookId: id)
                .appendingPathComponent(AudiobookImporter.coverFileName)
            if FileManager.default.fileExists(atPath: file.path) { return file }
        }
        lock.lock()
        let value: [String]? = entries[id]
        lock.unlock()
        guard let value, value.count == 2 else { return nil }
        let thumb: String = value[0]
        let full: String = value[1]
        let chosen: String = preferFull ? (full.isEmpty ? thumb : full) : (thumb.isEmpty ? full : thumb)
        return chosen.isEmpty ? nil : URL(string: chosen)
    }
}
