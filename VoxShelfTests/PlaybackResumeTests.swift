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

    @Test func resumeLoadsSavedChapterAndPosition() async {
        let (service, mock, store) = make()
        await store.saveProgress(bookId: "42", bookTitle: "Sample", sectionIndex: 1, sectionTitle: "Two", elapsedSeconds: 30, totalSectionSeconds: 60)
        await service.resume(book: makeSampleDetail())
        #expect(service.sectionIndex == 1)
        #expect(mock.loadedURL?.lastPathComponent == "2.mp3")
        #expect(mock.loadedStart == 30)
    }

    @Test func pauseAndSeekPersistProgress() async throws {
        let (service, _, store) = make()
        await service.play(book: makeSampleDetail(), sectionIndex: 0)
        service.seek(to: 20)
        try await Task.sleep(for: .milliseconds(100))
        let afterSeek = await store.progress(for: "42")
        #expect(afterSeek?.elapsedSeconds == 20)
        service.skip(by: 10)
        service.pause()
        try await Task.sleep(for: .milliseconds(100))
        let afterPause = await store.progress(for: "42")
        #expect(afterPause?.elapsedSeconds == 30)
    }

    @Test func chapterEndAdvances() async throws {
        let (service, mock, store) = make()
        await service.play(book: makeSampleDetail(), sectionIndex: 0)
        mock.onItemEnded?()
        try await Task.sleep(for: .milliseconds(100))
        #expect(service.sectionIndex == 1)
        let saved = await store.progress(for: "42")
        #expect(saved?.sectionIndex == 1)
    }
}
