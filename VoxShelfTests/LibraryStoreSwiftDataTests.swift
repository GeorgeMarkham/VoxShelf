import Testing
import Foundation
@testable import VoxShelf

@MainActor
struct LibraryStoreSwiftDataTests {
    private func makeStore() -> LibraryStore {
        LibraryStore(modelContainer: LibraryStore.makeContainer(inMemory: true))
    }

    @Test func upsertsProgress() {
        let store = makeStore()
        store.saveProgress(bookId: "1", bookTitle: "A", sectionIndex: 0, sectionTitle: "C1", elapsedSeconds: 10, totalSectionSeconds: 100)
        store.saveProgress(bookId: "1", bookTitle: "A", sectionIndex: 2, sectionTitle: "C3", elapsedSeconds: 42, totalSectionSeconds: 100)
        let record = store.progress(for: "1")
        #expect(record?.sectionIndex == 2)
        #expect(record?.elapsedSeconds == 42)
    }

    @Test func mostRecentProgress() {
        let store = makeStore()
        store.saveProgress(bookId: "1", bookTitle: "A", sectionIndex: 0, sectionTitle: "C", elapsedSeconds: 1, totalSectionSeconds: nil, updatedAt: Date(timeIntervalSince1970: 100))
        store.saveProgress(bookId: "2", bookTitle: "B", sectionIndex: 0, sectionTitle: "C", elapsedSeconds: 1, totalSectionSeconds: nil, updatedAt: Date(timeIntervalSince1970: 200))
        #expect(store.mostRecentProgress()?.bookId == "2")
    }

    @Test func clearProgressOnlyTargetsBook() {
        let store = makeStore()
        store.saveProgress(bookId: "1", bookTitle: "A", sectionIndex: 0, sectionTitle: "C", elapsedSeconds: 1, totalSectionSeconds: nil)
        store.saveProgress(bookId: "2", bookTitle: "B", sectionIndex: 0, sectionTitle: "C", elapsedSeconds: 1, totalSectionSeconds: nil)
        store.clearProgress(for: "1")
        #expect(store.progress(for: "1") == nil)
        #expect(store.progress(for: "2") != nil)
    }

    @Test func togglesBookmark() {
        let store = makeStore()
        let book = Book(id: "9", title: "Z")
        store.toggleBookmark(for: book)
        #expect(store.isBookmarked(bookId: "9"))
        store.toggleBookmark(for: book)
        #expect(!store.isBookmarked(bookId: "9"))
    }

    @Test func downloadedChapterCRUD() {
        let store = makeStore()
        store.recordDownloadedChapter(bookId: "1", bookTitle: "A", sectionIndex: 0, relativeFilePath: "a.mp3", fileBytes: 5)
        store.recordDownloadedChapter(bookId: "1", bookTitle: "A", sectionIndex: 1, relativeFilePath: "b.mp3", fileBytes: 6)
        #expect(store.downloadedChapters(for: "1").count == 2)
        #expect(store.downloadedChapter(bookId: "1", sectionIndex: 1)?.fileBytes == 6)
        store.removeDownloadedChapters(for: "1")
        #expect(store.downloadedChapters(for: "1").isEmpty)
    }
}
