import Foundation
import SwiftData
import Observation

@MainActor @Observable
final class LibraryStore {
    @ObservationIgnored let modelContainer: ModelContainer
    @ObservationIgnored private var context: ModelContext { modelContainer.mainContext }

    /// Bumped on every change so observing views refresh.
    private(set) var revision: Int = 0

    init(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
    }

    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let schema = Schema([
            PlaybackProgressRecord.self,
            SavedBookRecord.self,
            DownloadedChapterRecord.self
        ])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        if let container = try? ModelContainer(for: schema, configurations: [config]) {
            return container
        }
        // Persistent store unreadable: fall back to memory so the app still launches.
        let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        do {
            return try ModelContainer(for: schema, configurations: [memory])
        } catch {
            fatalError("Could not create in-memory ModelContainer: \(error)")
        }
    }

    private func commit(notify: Bool = true) {
        do {
            try context.save()
        } catch {
            context.rollback()
        }
        if notify { revision += 1 }
    }

    // MARK: Progress

    func saveProgress(
        bookId: String,
        bookTitle: String,
        authorsSummary: String = "",
        sectionIndex: Int,
        sectionTitle: String,
        elapsedSeconds: Double,
        totalSectionSeconds: Double?,
        updatedAt: Date = .now,
        notify: Bool = true
    ) {
        if let existing = progress(for: bookId) {
            existing.bookTitle = bookTitle
            existing.authorsSummary = authorsSummary
            existing.sectionIndex = sectionIndex
            existing.sectionTitle = sectionTitle
            existing.elapsedSeconds = elapsedSeconds
            existing.totalSectionSeconds = totalSectionSeconds
            existing.updatedAt = updatedAt
        } else {
            context.insert(PlaybackProgressRecord(
                bookId: bookId,
                bookTitle: bookTitle,
                authorsSummary: authorsSummary,
                sectionIndex: sectionIndex,
                sectionTitle: sectionTitle,
                elapsedSeconds: elapsedSeconds,
                totalSectionSeconds: totalSectionSeconds,
                updatedAt: updatedAt
            ))
        }
        commit(notify: notify)
    }

    func progress(for bookId: String) -> PlaybackProgressRecord? {
        let descriptor = FetchDescriptor<PlaybackProgressRecord>(
            predicate: #Predicate<PlaybackProgressRecord> { $0.bookId == bookId }
        )
        return (try? context.fetch(descriptor))?.first
    }

    func mostRecentProgress() -> PlaybackProgressRecord? {
        var descriptor = FetchDescriptor<PlaybackProgressRecord>(
            sortBy: [SortDescriptor(\PlaybackProgressRecord.updatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return (try? context.fetch(descriptor))?.first
    }

    func recentProgress(limit: Int = 12) -> [PlaybackProgressRecord] {
        var descriptor = FetchDescriptor<PlaybackProgressRecord>(
            sortBy: [SortDescriptor(\PlaybackProgressRecord.updatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return (try? context.fetch(descriptor)) ?? []
    }

    func clearProgress(for bookId: String) {
        if let existing = progress(for: bookId) {
            context.delete(existing)
            commit()
        }
    }

    // MARK: Bookmarks

    func savedBooks() -> [SavedBookRecord] {
        let descriptor = FetchDescriptor<SavedBookRecord>(
            sortBy: [SortDescriptor(\SavedBookRecord.savedAt, order: .reverse)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    private func savedRecord(bookId: String) -> SavedBookRecord? {
        let descriptor = FetchDescriptor<SavedBookRecord>(
            predicate: #Predicate<SavedBookRecord> { $0.bookId == bookId }
        )
        return (try? context.fetch(descriptor))?.first
    }

    func isBookmarked(bookId: String) -> Bool {
        savedRecord(bookId: bookId) != nil
    }

    func toggleBookmark(for book: Book) {
        if let existing = savedRecord(bookId: book.id) {
            context.delete(existing)
        } else {
            context.insert(SavedBookRecord(
                bookId: book.id,
                title: book.title,
                authorsSummary: book.authorSummary,
                totalTime: book.totalTime
            ))
        }
        commit()
    }

    // MARK: Offline chapters

    func recordDownloadedChapter(
        bookId: String,
        bookTitle: String,
        sectionIndex: Int,
        relativeFilePath: String,
        fileBytes: Int64
    ) {
        if let existing = downloadedChapter(bookId: bookId, sectionIndex: sectionIndex) {
            existing.relativeFilePath = relativeFilePath
            existing.fileBytes = fileBytes
            existing.downloadedAt = .now
        } else {
            context.insert(DownloadedChapterRecord(
                bookId: bookId,
                bookTitle: bookTitle,
                sectionIndex: sectionIndex,
                relativeFilePath: relativeFilePath,
                fileBytes: fileBytes
            ))
        }
        commit()
    }

    func downloadedChapter(bookId: String, sectionIndex: Int) -> DownloadedChapterRecord? {
        let key = "\(bookId)_\(sectionIndex)"
        let descriptor = FetchDescriptor<DownloadedChapterRecord>(
            predicate: #Predicate<DownloadedChapterRecord> { $0.chapterKey == key }
        )
        return (try? context.fetch(descriptor))?.first
    }

    func downloadedChapters(for bookId: String) -> [DownloadedChapterRecord] {
        let descriptor = FetchDescriptor<DownloadedChapterRecord>(
            predicate: #Predicate<DownloadedChapterRecord> { $0.bookId == bookId },
            sortBy: [SortDescriptor(\DownloadedChapterRecord.sectionIndex)]
        )
        return (try? context.fetch(descriptor)) ?? []
    }

    func removeDownloadedChapters(for bookId: String) {
        for record in downloadedChapters(for: bookId) {
            context.delete(record)
        }
        commit()
    }
}
