import Foundation
import SwiftData
import Observation

@MainActor @Observable
final class LibraryStore {
    @ObservationIgnored let modelContainer: ModelContainer
    @ObservationIgnored private let database: LibraryDatabase
    private(set) var revision = 0

    init(modelContainer: ModelContainer) {
        self.modelContainer = modelContainer
        self.database = LibraryDatabase(modelContainer: modelContainer)
    }

    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let schema = Schema([PlaybackProgressRecord.self, SavedBookRecord.self, DownloadedChapterRecord.self])
        let cloudSchema = Schema([PlaybackProgressRecord.self, SavedBookRecord.self])
        let localSchema = Schema([DownloadedChapterRecord.self])
        // Progress and saved books sync through iCloud; downloaded files are per-device.
        let cloud = ModelConfiguration(
            "Cloud", schema: cloudSchema, isStoredInMemoryOnly: inMemory,
            cloudKitDatabase: inMemory ? .none : .private("iCloud.com.gmarkham.VoxShelf")
        )
        let local = ModelConfiguration(
            "default", schema: localSchema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none
        )
        if let container = try? ModelContainer(for: schema, configurations: [cloud, local]) { return container }
        let cloudOff = ModelConfiguration("Cloud", schema: cloudSchema, isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
        if let container = try? ModelContainer(for: schema, configurations: [cloudOff, local]) { return container }
        let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        do { return try ModelContainer(for: schema, configurations: [memory]) }
        catch { fatalError("Could not create in-memory ModelContainer: \(error)") }
    }

    func saveProgress(bookId: String, bookTitle: String, authorsSummary: String = "", sectionIndex: Int,
                      sectionTitle: String, elapsedSeconds: Double, totalSectionSeconds: Double?,
                      updatedAt: Date = .now, notify: Bool = true) async {
        await database.saveProgress(bookId: bookId, bookTitle: bookTitle, authorsSummary: authorsSummary,
                                    sectionIndex: sectionIndex, sectionTitle: sectionTitle,
                                    elapsedSeconds: elapsedSeconds, totalSectionSeconds: totalSectionSeconds, updatedAt: updatedAt)
        if notify { revision += 1 }
    }

    func progress(for bookId: String) async -> ProgressSnapshot? { await database.progress(bookId: bookId) }
    func clearProgress(for bookId: String) async {
        await database.clearProgress(bookId: bookId)
        revision += 1
    }
    func recentProgress(limit: Int = 12) async -> [ProgressSnapshot] { await database.recentProgress(limit: limit) }
    func savedBooks() async -> [SavedBookSnapshot] { await database.savedBooks() }
    func isBookmarked(bookId: String) async -> Bool { await database.isBookmarked(bookId: bookId) }

    func toggleBookmark(bookId: String, title: String, authorsSummary: String, totalTime: String?) async {
        await database.toggleBookmark(bookId: bookId, title: title, authorsSummary: authorsSummary, totalTime: totalTime)
        revision += 1
    }

    func downloadedChapter(bookId: String, sectionIndex: Int) async -> DownloadedChapterSnapshot? {
        await database.downloadedChapter(bookId: bookId, sectionIndex: sectionIndex)
    }

    func downloadedChapters(for bookId: String) async -> [DownloadedChapterSnapshot] {
        await database.downloadedChapters(bookId: bookId)
    }

    func recordDownloadedChapter(bookId: String, bookTitle: String, sectionIndex: Int,
                                 relativeFilePath: String, fileBytes: Int64) async {
        await database.recordDownloadedChapter(bookId: bookId, bookTitle: bookTitle, sectionIndex: sectionIndex,
                                               relativeFilePath: relativeFilePath, fileBytes: fileBytes)
        revision += 1
    }

    func removeDownloadedChapters(for bookId: String) async {
        await database.removeDownloadedChapters(bookId: bookId)
        revision += 1
    }
}
