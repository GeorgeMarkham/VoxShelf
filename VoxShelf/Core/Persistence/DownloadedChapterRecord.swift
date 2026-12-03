import Foundation
import SwiftData

@Model
final class DownloadedChapterRecord {
    @Attribute(.unique) var chapterKey: String
    var bookId: String
    var bookTitle: String
    var sectionIndex: Int
    var relativeFilePath: String
    var fileBytes: Int64
    var downloadedAt: Date

    init(
        bookId: String,
        bookTitle: String,
        sectionIndex: Int,
        relativeFilePath: String,
        fileBytes: Int64,
        downloadedAt: Date = .now
    ) {
        self.chapterKey = "\(bookId)_\(sectionIndex)"
        self.bookId = bookId
        self.bookTitle = bookTitle
        self.sectionIndex = sectionIndex
        self.relativeFilePath = relativeFilePath
        self.fileBytes = fileBytes
        self.downloadedAt = downloadedAt
    }
}
