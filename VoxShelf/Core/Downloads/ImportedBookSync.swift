import Foundation

nonisolated struct PulledImportedBook: Sendable {
    let bookId: String
    let detailData: Data
    let relativePath: String
    let bytes: Int64
}

/// Shares imported audiobook files between devices through the app's iCloud Drive container.
nonisolated enum ImportedBookSync {
    static let containerId = "iCloud.com.gmarkham.VoxShelf"
    private static let seenKey = "importedBookSync.seenIds.v1"

    private static func cloudBooksDirectory() -> URL? {
        guard let base = FileManager.default.url(forUbiquityContainerIdentifier: containerId) else { return nil }
        return base.appendingPathComponent("Documents", isDirectory: true)
            .appendingPathComponent("ImportedAudiobooks", isDirectory: true)
    }

    private static func seenIds() -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: seenKey) ?? [])
    }

    private static func markSeen(_ bookId: String) {
        var ids = seenIds()
        ids.insert(bookId)
        UserDefaults.standard.set(Array(ids), forKey: seenKey)
    }

    /// Copies a freshly imported book (audio, cover and details) into iCloud Drive.
    @concurrent
    static func upload(bookId: String, root: URL) async {
        markSeen(bookId)
        guard let cloud = cloudBooksDirectory() else { return }
        let manager = FileManager.default
        let source = OfflineStorage.bookDirectory(root: root, bookId: bookId)
        let destination = cloud.appendingPathComponent(bookId, isDirectory: true)
        try? manager.createDirectory(at: cloud, withIntermediateDirectories: true)
        guard !manager.fileExists(atPath: destination.path) else { return }
        var coordinationError: NSError?
        NSFileCoordinator().coordinate(writingItemAt: destination, options: .forReplacing, error: &coordinationError) { url in
            try? manager.copyItem(at: source, to: url)
        }
    }

    /// Downloads books imported on other devices that are not on this device yet.
    @concurrent
    static func pull(root: URL) async -> [PulledImportedBook] {
        guard let cloud = cloudBooksDirectory() else { return [] }
        let manager = FileManager.default
        guard let bookNames = try? manager.contentsOfDirectory(atPath: cloud.path) else { return [] }
        var seen = seenIds()
        var result: [PulledImportedBook] = []

        for bookId in bookNames where bookId.hasPrefix(AudiobookImporter.idPrefix) {
            if seen.contains(bookId) { continue }
            let local = OfflineStorage.bookDirectory(root: root, bookId: bookId)
            if manager.fileExists(atPath: local.path) {
                markSeen(bookId)
                seen.insert(bookId)
                continue
            }
            let cloudBook = cloud.appendingPathComponent(bookId, isDirectory: true)
            guard let entries = try? manager.contentsOfDirectory(atPath: cloudBook.path) else { continue }
            // Files not yet downloaded appear as ".name.icloud" placeholders.
            var names: [String] = []
            for entry in entries {
                if entry.hasPrefix(".") && entry.hasSuffix(".icloud") {
                    names.append(String(entry.dropFirst().dropLast(7)))
                } else if !entry.hasPrefix(".") {
                    names.append(entry)
                }
            }
            guard names.contains("detail.json"), names.contains(where: { $0.hasPrefix("chapter_0.") }) else { continue }

            let temp = local.deletingLastPathComponent().appendingPathComponent(bookId + ".partial", isDirectory: true)
            try? manager.removeItem(at: temp)
            do {
                try manager.createDirectory(at: temp, withIntermediateDirectories: true)
            } catch {
                continue
            }
            var complete = true
            for name in names {
                let ok = coordinatedCopy(from: cloudBook.appendingPathComponent(name), to: temp.appendingPathComponent(name))
                if !ok {
                    complete = false
                    break
                }
            }
            guard complete else {
                try? manager.removeItem(at: temp)
                continue
            }
            do {
                try manager.moveItem(at: temp, to: local)
            } catch {
                try? manager.removeItem(at: temp)
                continue
            }

            guard let data = try? Data(contentsOf: local.appendingPathComponent("detail.json")),
                  let audioName = names.first(where: { $0.hasPrefix("chapter_0.") }) else { continue }
            let size = (try? manager.attributesOfItem(atPath: local.appendingPathComponent(audioName).path)[.size] as? NSNumber)?.int64Value ?? 0
            markSeen(bookId)
            seen.insert(bookId)
            result.append(PulledImportedBook(
                bookId: bookId, detailData: data,
                relativePath: "OfflineAudiobooks/\(bookId)/\(audioName)", bytes: size
            ))
        }
        return result
    }

    /// A coordinated read makes iCloud download the file first if it is only a placeholder.
    private static func coordinatedCopy(from source: URL, to destination: URL) -> Bool {
        var coordinationError: NSError?
        var copied = false
        NSFileCoordinator().coordinate(readingItemAt: source, options: [], error: &coordinationError) { url in
            copied = (try? FileManager.default.copyItem(at: url, to: destination)) != nil
        }
        return copied && coordinationError == nil
    }
}
