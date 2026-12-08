import Foundation
import SwiftData

@ModelActor
actor LibraryDatabase {
    func saveProgress(
        bookId: String,
        bookTitle: String,
        authorsSummary: String,
        sectionIndex: Int,
        sectionTitle: String,
        elapsedSeconds: Double,
        totalSectionSeconds: Double?,
        updatedAt: Date
    ) {
        let descriptor = FetchDescriptor<PlaybackProgressRecord>(
            predicate: #Predicate<PlaybackProgressRecord> { $0.bookId == bookId }
        )
        if let record = (try? modelContext.fetch(descriptor))?.first {
            record.bookTitle = bookTitle
            record.authorsSummary = authorsSummary
            record.sectionIndex = sectionIndex
            record.sectionTitle = sectionTitle
            record.elapsedSeconds = elapsedSeconds
            record.totalSectionSeconds = totalSectionSeconds
            record.updatedAt = updatedAt
        } else {
            modelContext.insert(PlaybackProgressRecord(
                bookId: bookId, bookTitle: bookTitle, authorsSummary: authorsSummary,
                sectionIndex: sectionIndex, sectionTitle: sectionTitle,
                elapsedSeconds: elapsedSeconds, totalSectionSeconds: totalSectionSeconds, updatedAt: updatedAt
            ))
        }
        try? modelContext.save()
    }

    func clearProgress(bookId: String) {
        let descriptor = FetchDescriptor<PlaybackProgressRecord>(predicate: #Predicate<PlaybackProgressRecord> { $0.bookId == bookId })
        if let record = (try? modelContext.fetch(descriptor))?.first {
            modelContext.delete(record)
            try? modelContext.save()
        }
    }

    func progress(bookId: String) -> ProgressSnapshot? {
        let descriptor = FetchDescriptor<PlaybackProgressRecord>(
            predicate: #Predicate<PlaybackProgressRecord> { $0.bookId == bookId }
        )
        guard let record = (try? modelContext.fetch(descriptor))?.first else { return nil }
        return ProgressSnapshot(
            bookId: record.bookId, bookTitle: record.bookTitle, authorsSummary: record.authorsSummary,
            sectionIndex: record.sectionIndex, sectionTitle: record.sectionTitle,
            elapsedSeconds: record.elapsedSeconds, totalSectionSeconds: record.totalSectionSeconds,
            updatedAt: record.updatedAt
        )
    }

    func recentProgress(limit: Int) -> [ProgressSnapshot] {
        var descriptor = FetchDescriptor<PlaybackProgressRecord>(
            sortBy: [SortDescriptor(\PlaybackProgressRecord.updatedAt, order: .reverse)]
        )
        descriptor.fetchLimit = limit
        return ((try? modelContext.fetch(descriptor)) ?? []).map {
            ProgressSnapshot(
                bookId: $0.bookId, bookTitle: $0.bookTitle, authorsSummary: $0.authorsSummary,
                sectionIndex: $0.sectionIndex, sectionTitle: $0.sectionTitle,
                elapsedSeconds: $0.elapsedSeconds, totalSectionSeconds: $0.totalSectionSeconds, updatedAt: $0.updatedAt
            )
        }
    }

    func savedBooks() -> [SavedBookSnapshot] {
        let descriptor = FetchDescriptor<SavedBookRecord>(sortBy: [SortDescriptor(\SavedBookRecord.savedAt, order: .reverse)])
        return ((try? modelContext.fetch(descriptor)) ?? []).map {
            SavedBookSnapshot(bookId: $0.bookId, title: $0.title, authorsSummary: $0.authorsSummary, totalTime: $0.totalTime, savedAt: $0.savedAt)
        }
    }

    func isBookmarked(bookId: String) -> Bool {
        let descriptor = FetchDescriptor<SavedBookRecord>(predicate: #Predicate<SavedBookRecord> { $0.bookId == bookId })
        return (try? modelContext.fetch(descriptor))?.first != nil
    }

    func toggleBookmark(bookId: String, title: String, authorsSummary: String, totalTime: String?) {
        let id = bookId
        let descriptor = FetchDescriptor<SavedBookRecord>(predicate: #Predicate<SavedBookRecord> { $0.bookId == id })
        if let record = (try? modelContext.fetch(descriptor))?.first {
            modelContext.delete(record)
        } else {
            modelContext.insert(SavedBookRecord(bookId: bookId, title: title, authorsSummary: authorsSummary, totalTime: totalTime))
        }
        try? modelContext.save()
    }

    func downloadedChapter(bookId: String, sectionIndex: Int) -> DownloadedChapterSnapshot? {
        let key = "\(bookId)_\(sectionIndex)"
        let descriptor = FetchDescriptor<DownloadedChapterRecord>(predicate: #Predicate<DownloadedChapterRecord> { $0.chapterKey == key })
        guard let record = (try? modelContext.fetch(descriptor))?.first else { return nil }
        return DownloadedChapterSnapshot(bookId: record.bookId, bookTitle: record.bookTitle, sectionIndex: record.sectionIndex, relativeFilePath: record.relativeFilePath, fileBytes: record.fileBytes)
    }

    func downloadedChapters(bookId: String) -> [DownloadedChapterSnapshot] {
        let descriptor = FetchDescriptor<DownloadedChapterRecord>(
            predicate: #Predicate<DownloadedChapterRecord> { $0.bookId == bookId },
            sortBy: [SortDescriptor(\DownloadedChapterRecord.sectionIndex)]
        )
        return ((try? modelContext.fetch(descriptor)) ?? []).map {
            DownloadedChapterSnapshot(bookId: $0.bookId, bookTitle: $0.bookTitle, sectionIndex: $0.sectionIndex, relativeFilePath: $0.relativeFilePath, fileBytes: $0.fileBytes)
        }
    }

    func recordDownloadedChapter(bookId: String, bookTitle: String, sectionIndex: Int, relativeFilePath: String, fileBytes: Int64) {
        let key = "\(bookId)_\(sectionIndex)"
        let descriptor = FetchDescriptor<DownloadedChapterRecord>(predicate: #Predicate<DownloadedChapterRecord> { $0.chapterKey == key })
        if let record = (try? modelContext.fetch(descriptor))?.first {
            record.relativeFilePath = relativeFilePath
            record.fileBytes = fileBytes
            record.downloadedAt = .now
        } else {
            modelContext.insert(DownloadedChapterRecord(bookId: bookId, bookTitle: bookTitle, sectionIndex: sectionIndex, relativeFilePath: relativeFilePath, fileBytes: fileBytes))
        }
        try? modelContext.save()
    }

    func removeDownloadedChapters(bookId: String) {
        let descriptor = FetchDescriptor<DownloadedChapterRecord>(predicate: #Predicate<DownloadedChapterRecord> { $0.bookId == bookId })
        for record in (try? modelContext.fetch(descriptor)) ?? [] { modelContext.delete(record) }
        try? modelContext.save()
    }
}
