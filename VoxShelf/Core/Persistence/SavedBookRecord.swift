import Foundation
import SwiftData

@Model
final class SavedBookRecord {
    var bookId: String = ""
    var title: String = ""
    var authorsSummary: String = ""
    var totalTime: String?
    var savedAt: Date = Date.now

    init(
        bookId: String,
        title: String,
        authorsSummary: String,
        totalTime: String? = nil,
        savedAt: Date = .now
    ) {
        self.bookId = bookId
        self.title = title
        self.authorsSummary = authorsSummary
        self.totalTime = totalTime
        self.savedAt = savedAt
    }
}
