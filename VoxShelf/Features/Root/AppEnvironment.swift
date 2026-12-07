import Foundation
import Observation

@MainActor @Observable
final class AppEnvironment {
    let library: LibraryStore
    let downloads: OfflineDownloadService
    let player: AudiobookPlayerService
    let catalog: CatalogService
    var isNowPlayingPresented: Bool = false

    init() {
        let stub = ProcessInfo.processInfo.arguments.contains("-UITestingStubMode")
        let container = LibraryStore.makeContainer(inMemory: stub)
        let library = LibraryStore(modelContainer: container)
        let root: URL = stub
            ? FileManager.default.temporaryDirectory.appendingPathComponent("VoxShelfUITests", isDirectory: true)
            : OfflineStorage.defaultRoot()

        let http: HTTPClientProtocol = stub ? StubHTTPClient() : URLSessionHTTPClient()
        let files: FileDownloadClientProtocol = stub ? StubFileDownloadClient() : URLSessionFileDownloadClient()

        self.library = library
        self.catalog = CatalogService(api: LibriVoxAPI(httpClient: http), storageRoot: root)
        self.downloads = OfflineDownloadService(storageRoot: root, client: files, library: library)
        self.player = AudiobookPlayerService(player: AVAudioPlayerAdapter(), library: library, storageRoot: root)
    }

    func resume(bookId: String) {
        Task { @MainActor in
            do {
                let detail = try await catalog.details(for: bookId)
                await player.resume(book: detail)
            } catch is CancellationError {
                return
            } catch {
                player.playbackError = "We couldn't load this audiobook. Check your connection and try again."
            }
        }
    }
}
