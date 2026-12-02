import Foundation
import SwiftData

@Model
final class PlaybackProgressRecord {
    @Attribute(.unique) var bookId: String
    var bookTitle: String
    var authorsSummary: String = ""
    var sectionIndex: Int
    var sectionTitle: String
    var elapsedSeconds: Double
    var totalSectionSeconds: Double?
    var updatedAt: Date

    init(
        bookId: String,
        bookTitle: String,
        authorsSummary: String = "",
        sectionIndex: Int,
        sectionTitle: String,
        elapsedSeconds: Double,
        totalSectionSeconds: Double? = nil,
        updatedAt: Date = .now
    ) {
        self.bookId = bookId
        self.bookTitle = bookTitle
        self.authorsSummary = authorsSummary
        self.sectionIndex = sectionIndex
        self.sectionTitle = sectionTitle
        self.elapsedSeconds = elapsedSeconds
        self.totalSectionSeconds = totalSectionSeconds
        self.updatedAt = updatedAt
    }

    var progressFraction: Double {
        guard let total = totalSectionSeconds, total > 0 else { return 0 }
        return min(max(elapsedSeconds / total, 0), 1)
    }
}
