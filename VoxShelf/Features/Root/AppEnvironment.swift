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
        self.storageRoot = root
        self.catalog = CatalogService(api: LibriVoxAPI(httpClient: http), storageRoot: root)
        self.downloads = OfflineDownloadService(storageRoot: root, client: files, library: library)
        self.player = AudiobookPlayerService(player: AVAudioPlayerAdapter(), library: library, storageRoot: root)
    }

    /// The book currently loaded in the audio player, if any.
    var currentBook: BookDetail? { player.currentBook }

    private let storageRoot: URL

    func importAudiobook(from url: URL) {
        Task { @MainActor in
            do {
                let item = try await AudiobookImporter.importFile(at: url, root: storageRoot)
                let author = Author(firstName: item.author.isEmpty ? nil : item.author, lastName: nil)
                let total = AudiobookImporter.formatTotalTime(item.durationSeconds)
                var sections: [ChapterSection] = []
                if item.chapters.isEmpty {
                    sections = [ChapterSection(
                        id: item.bookId + "-1",
                        sectionNumber: 1,
                        title: item.title,
                        playtimeSeconds: item.durationSeconds,
                        streamURL: nil
                    )]
                } else {
                    for (index, chapter) in item.chapters.enumerated() {
                        sections.append(ChapterSection(
                            id: item.bookId + "-\(index + 1)",
                            sectionNumber: index + 1,
                            title: chapter.title,
                            playtimeSeconds: chapter.durationSeconds,
                            streamURL: nil,
                            fileOffsetSeconds: chapter.startSeconds
                        ))
                    }
                }
                let detail = BookDetail(
                    id: item.bookId,
                    title: item.title,
                    description: item.summary,
                    authors: item.author.isEmpty ? [] : [author],
                    totalTime: total,
                    sections: sections
                )
                if let data = try? JSONEncoder().encode(detail) {
                    let files = OfflineFileStore(root: storageRoot)
                    await files.writeDetail(data, bookId: item.bookId)
                }
                // Every chapter points at the one shared file; its size is counted once.
                for index in sections.indices {
                    await library.recordDownloadedChapter(
                        bookId: item.bookId, bookTitle: item.title, sectionIndex: index,
                        relativeFilePath: item.relativePath, fileBytes: index == 0 ? item.bytes : 0
                    )
                }
                await library.toggleBookmark(
                    bookId: item.bookId, title: item.title,
                    authorsSummary: detail.authorSummary, totalTime: total
                )
                await player.play(book: detail, sectionIndex: 0)
            } catch {
                player.playbackError = "We couldn't import that audiobook."
            }
        }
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
