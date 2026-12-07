import Foundation

nonisolated struct ProgressSnapshot: Sendable, Identifiable {
    var id: String { bookId }
    let bookId: String
    let bookTitle: String
    let authorsSummary: String
    let sectionIndex: Int
    let sectionTitle: String
    let elapsedSeconds: Double
    let totalSectionSeconds: Double?
    let updatedAt: Date
    var progressFraction: Double {
        guard let totalSectionSeconds, totalSectionSeconds > 0 else { return 0 }
        return min(max(elapsedSeconds / totalSectionSeconds, 0), 1)
    }
}

nonisolated struct SavedBookSnapshot: Sendable, Identifiable {
    var id: String { bookId }
    let bookId: String
    let title: String
    let authorsSummary: String
    let totalTime: String?
    let savedAt: Date
}

nonisolated struct DownloadedChapterSnapshot: Sendable {
    let bookId: String
    let bookTitle: String
    let sectionIndex: Int
    let relativeFilePath: String
    let fileBytes: Int64
}
