import Testing
import Foundation
@testable import VoxShelf

@MainActor
final class MockAudioPlayer: AudioPlayerProtocol {
    var onTimeUpdate: ((Double, Double?) -> Void)?
    var onItemEnded: (() -> Void)?
    var onExternalPause: (() -> Void)?
    var onExternalPlay: (() -> Void)?
    var onFailure: (() -> Void)?
    var loadedURL: URL?
    var loadedStart: Double = 0
    var seeks: [Double] = []

    func load(url: URL, startAt seconds: Double) { loadedURL = url; loadedStart = seconds }
    func play() {}
    func pause() {}
    func seek(to seconds: Double) { seeks.append(seconds) }
    func setRate(_ rate: Float) {}
}

struct MockFileClient: FileDownloadClientProtocol {
    func downloadFile(from remoteURL: URL) async throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("mock_\(UUID().uuidString).mp3")
        try Data(repeating: 1, count: 16).write(to: url)
        return url
    }
}

@MainActor
func makeSampleDetail() -> BookDetail {
    BookDetail(
        id: "42",
        title: "Sample",
        authors: [Author(firstName: "A", lastName: "B")],
        sections: [
            ChapterSection(id: "1", sectionNumber: 1, title: "One", playtimeSeconds: 60, streamURL: URL(string: "https://example.com/1.mp3")),
            ChapterSection(id: "2", sectionNumber: 2, title: "Two", playtimeSeconds: 60, streamURL: URL(string: "https://example.com/2.mp3"))
        ]
    )
}

@MainActor
struct OfflineDownloadTests {
    private func makeRoot() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("VoxTests_\(UUID().uuidString)", isDirectory: true)
    }

    @Test func downloadWritesFilesAndRecords() async throws {
        let root = makeRoot()
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = LibraryStore(modelContainer: LibraryStore.makeContainer(inMemory: true))
        let service = OfflineDownloadService(storageRoot: root, client: MockFileClient(), library: store)
        let detail = makeSampleDetail()
        service.downloadBook(detail)
        var count = 0
        for _ in 0..<100 {
            count = await store.downloadedChapters(for: detail.id).count
            if count == 2 { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(count == 2)
        let path = root.appendingPathComponent(OfflineStorage.relativePath(bookId: detail.id, sectionIndex: 0)).path
        #expect(FileManager.default.fileExists(atPath: path))

        service.deleteDownload(bookId: detail.id)
        for _ in 0..<100 {
            if !FileManager.default.fileExists(atPath: path) { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        let downloadedAfterDelete = await store.downloadedChapters(for: detail.id)
        #expect(downloadedAfterDelete.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: path))
    }

    @Test func playerPrefersLocalFile() async throws {
        let root = makeRoot()
        let store = LibraryStore(modelContainer: LibraryStore.makeContainer(inMemory: true))
        let relative = OfflineStorage.relativePath(bookId: "42", sectionIndex: 0)
        let local = root.appendingPathComponent(relative)
        try FileManager.default.createDirectory(at: local.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: 1, count: 4).write(to: local)
        await store.recordDownloadedChapter(bookId: "42", bookTitle: "Sample", sectionIndex: 0, relativeFilePath: relative, fileBytes: 4)

        let mock = MockAudioPlayer()
        let service = AudiobookPlayerService(player: mock, library: store, storageRoot: root)
        await service.play(book: makeSampleDetail(), sectionIndex: 0)
        #expect(mock.loadedURL == local)
        #expect(service.isPlayingOffline)

        await service.play(book: makeSampleDetail(), sectionIndex: 1)
        #expect(mock.loadedURL?.scheme == "https")
        #expect(!service.isPlayingOffline)
    }
}
