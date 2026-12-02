import Testing
import Foundation
@testable import VoxShelf

@MainActor
struct PlaybackResumeTests {
    private func make() -> (AudiobookPlayerService, MockAudioPlayer, LibraryStore) {
        let store = LibraryStore(modelContainer: LibraryStore.makeContainer(inMemory: true))
        let mock = MockAudioPlayer()
        let service = AudiobookPlayerService(
            player: mock,
            library: store,
            storageRoot: FileManager.default.temporaryDirectory.appendingPathComponent("VoxResume_\(UUID().uuidString)")
        )
        return (service, mock, store)
    }

    @Test func resumeLoadsSavedChapterAndPosition() {
        let (service, mock, store) = make()
        store.saveProgress(bookId: "42", bookTitle: "Sample", sectionIndex: 1, sectionTitle: "Two", elapsedSeconds: 30, totalSectionSeconds: 60)
        service.resume(book: makeSampleDetail())
        #expect(service.sectionIndex == 1)
        #expect(mock.loadedURL?.lastPathComponent == "2.mp3")
        #expect(mock.loadedStart == 30)
    }

    @Test func pauseAndSeekPersistProgress() {
        let (service, _, store) = make()
        service.play(book: makeSampleDetail(), sectionIndex: 0)
        service.seek(to: 20)
        #expect(store.progress(for: "42")?.elapsedSeconds == 20)
        service.skip(by: 10)
        service.pause()
        #expect(store.progress(for: "42")?.elapsedSeconds == 30)
    }

    @Test func chapterEndAdvances() {
        let (service, mock, store) = make()
        service.play(book: makeSampleDetail(), sectionIndex: 0)
        mock.onItemEnded?()
        #expect(service.sectionIndex == 1)
        #expect(store.progress(for: "42")?.sectionIndex == 1)
    }
}
