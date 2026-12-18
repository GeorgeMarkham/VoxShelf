import Foundation
import AVFoundation

struct ImportedChapter: Sendable {
    let title: String
    let startSeconds: Double
    let durationSeconds: Int
}

struct ImportedAudiobook: Sendable {
    let bookId: String
    let title: String
    let author: String
    let summary: String?
    let durationSeconds: Int
    let relativePath: String
    let bytes: Int64
    /// Embedded chapter markers; empty when the file has none.
    let chapters: [ImportedChapter]
}

nonisolated enum AudiobookImporter {
    static let idPrefix = "local-"
    static let coverFileName = "cover.jpg"

    /// Copies a user-picked audio file into app storage and reads its metadata, chapters and cover.
    @concurrent
    static func importFile(at source: URL, root: URL) async throws -> ImportedAudiobook {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }

        let bookId = idPrefix + UUID().uuidString
        let ext = source.pathExtension.isEmpty ? "m4b" : source.pathExtension.lowercased()
        let relative = "OfflineAudiobooks/\(bookId)/chapter_0.\(ext)"
        let destination = root.appendingPathComponent(relative)
        let bookDirectory = destination.deletingLastPathComponent()
        let manager = FileManager.default
        try manager.createDirectory(at: bookDirectory, withIntermediateDirectories: true)
        try manager.copyItem(at: source, to: destination)

        let size = (try? manager.attributesOfItem(atPath: destination.path)[.size] as? NSNumber)?.int64Value ?? 0

        let asset = AVURLAsset(url: destination)
        var title = source.deletingPathExtension().lastPathComponent
        var author = ""
        var summary: String?
        var totalSeconds: Double = 0
        if let duration = try? await asset.load(.duration), duration.seconds.isFinite {
            totalSeconds = duration.seconds
        }
        if let items = try? await asset.load(.commonMetadata) {
            for item in items {
                guard let key = item.commonKey else { continue }
                if key == .commonKeyArtwork {
                    let data: Data? = try? await item.load(.dataValue)
                    if let data, !data.isEmpty {
                        try? data.write(to: bookDirectory.appendingPathComponent(coverFileName), options: .atomic)
                    }
                    continue
                }
                let value: String? = try? await item.load(.stringValue)
                guard let text = value?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { continue }
                if key == .commonKeyTitle { title = text }
                if key == .commonKeyArtist || key == .commonKeyAuthor, author.isEmpty { author = text }
                if key == .commonKeyDescription, summary == nil { summary = text }
            }
        }

        let chapters = await loadChapters(asset: asset, total: totalSeconds)

        return ImportedAudiobook(
            bookId: bookId, title: title, author: author, summary: summary,
            durationSeconds: Int(totalSeconds), relativePath: relative, bytes: size,
            chapters: chapters
        )
    }

    private static func loadChapters(asset: AVURLAsset, total: Double) async -> [ImportedChapter] {
        var groups: [AVTimedMetadataGroup] = []
        if let found = try? await asset.loadChapterMetadataGroups(bestMatchingPreferredLanguages: Locale.preferredLanguages) {
            groups = found
        }
        if groups.isEmpty, let locales = try? await asset.load(.availableChapterLocales) {
            for locale in locales {
                let found = try? await asset.loadChapterMetadataGroups(withTitleLocale: locale, containingItemsWithCommonKeys: [])
                if let found, !found.isEmpty {
                    groups = found
                    break
                }
            }
        }

        var marks: [(title: String, start: Double)] = []
        for group in groups {
            let start = group.timeRange.start.seconds
            guard start.isFinite, start >= 0 else { continue }
            var name = ""
            for item in group.items {
                let value: String? = try? await item.load(.stringValue)
                guard let text = value?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { continue }
                if item.commonKey == .commonKeyTitle {
                    name = text
                    break
                }
                if name.isEmpty { name = text }
            }
            marks.append((title: name, start: start))
        }
        marks.sort { $0.start < $1.start }

        var chapters: [ImportedChapter] = []
        for (index, mark) in marks.enumerated() {
            let end: Double = index + 1 < marks.count ? marks[index + 1].start : total
            let length = max(Int((end - mark.start).rounded()), 0)
            let name = mark.title.isEmpty ? "Chapter \(index + 1)" : mark.title
            chapters.append(ImportedChapter(title: name, startSeconds: mark.start, durationSeconds: length))
        }
        return chapters
    }

    static func formatTotalTime(_ seconds: Int) -> String {
        let h = seconds / 3600
        let m = (seconds % 3600) / 60
        let s = seconds % 60
        return String(format: "%d:%02d:%02d", h, m, s)
    }
}
