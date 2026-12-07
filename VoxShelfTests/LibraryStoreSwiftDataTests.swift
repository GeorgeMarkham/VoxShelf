import Testing
import Foundation
@testable import VoxShelf

@MainActor
struct LibraryStoreSwiftDataTests {
    private func makeStore() -> LibraryStore {
        LibraryStore(modelContainer: LibraryStore.makeContainer(inMemory: true))
    }

    @Test func upsertsProgress() async {
        let store = makeStore()
        await store.saveProgress(bookId: "1", bookTitle: "A", sectionIndex: 0, sectionTitle: "C1", elapsedSeconds: 10, totalSectionSeconds: 100)
        await store.saveProgress(bookId: "1", bookTitle: "A", sectionIndex: 2, sectionTitle: "C3", elapsedSeconds: 42, totalSectionSeconds: 100)
        let record = await store.progress(for: "1")
        #expect(record?.sectionIndex == 2)
        #expect(record?.elapsedSeconds == 42)
    }

    @Test func mostRecentProgress() async {
        let store = makeStore()
        await store.saveProgress(bookId: "1", bookTitle: "A", sectionIndex: 0, sectionTitle: "C", elapsedSeconds: 1, totalSectionSeconds: nil, updatedAt: Date(timeIntervalSince1970: 100))
        await store.saveProgress(bookId: "2", bookTitle: "B", sectionIndex: 0, sectionTitle: "C", elapsedSeconds: 1, totalSectionSeconds: nil, updatedAt: Date(timeIntervalSince1970: 200))
        let recent = await store.recentProgress(limit: 1)
        #expect(recent.first?.bookId == "2")
    }

    @Test func clearProgressOnlyTargetsBook() async {
        let store = makeStore()
        await store.saveProgress(bookId: "1", bookTitle: "A", sectionIndex: 0, sectionTitle: "C", elapsedSeconds: 1, totalSectionSeconds: nil)
        await store.saveProgress(bookId: "2", bookTitle: "B", sectionIndex: 0, sectionTitle: "C", elapsedSeconds: 1, totalSectionSeconds: nil)
        await store.clearProgress(for: "1")
        let first = await store.progress(for: "1")
        let second = await store.progress(for: "2")
        #expect(first == nil)
        #expect(second != nil)
    }

    @Test func togglesBookmark() async {
        let store = makeStore()
        let book = Book(id: "9", title: "Z")
        await store.toggleBookmark(bookId: book.id, title: book.title, authorsSummary: book.authorSummary, totalTime: book.totalTime)
        let bookmarked = await store.isBookmarked(bookId: "9")
        #expect(bookmarked)
        await store.toggleBookmark(bookId: book.id, title: book.title, authorsSummary: book.authorSummary, totalTime: book.totalTime)
        let removed = await store.isBookmarked(bookId: "9")
        #expect(!removed)
    }

    @Test func downloadedChapterCRUD() async {
        let store = makeStore()
        await store.recordDownloadedChapter(bookId: "1", bookTitle: "A", sectionIndex: 0, relativeFilePath: "a.mp3", fileBytes: 5)
        await store.recordDownloadedChapter(bookId: "1", bookTitle: "A", sectionIndex: 1, relativeFilePath: "b.mp3", fileBytes: 6)
        let chapters = await store.downloadedChapters(for: "1")
        let second = await store.downloadedChapter(bookId: "1", sectionIndex: 1)
        #expect(chapters.count == 2)
        #expect(second?.fileBytes == 6)
        await store.removeDownloadedChapters(for: "1")
        let removed = await store.downloadedChapters(for: "1")
        #expect(removed.isEmpty)
    }
}
