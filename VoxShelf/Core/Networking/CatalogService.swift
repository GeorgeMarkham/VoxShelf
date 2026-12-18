import Foundation
import Observation

/// Wraps `LibriVoxAPI` for the UI and falls back to book details cached by offline downloads.
@MainActor @Observable
final class CatalogService {
    @ObservationIgnored let api: LibriVoxAPI
    @ObservationIgnored private let files: OfflineFileStore

    init(api: LibriVoxAPI, storageRoot: URL) {
        self.api = api
        self.files = OfflineFileStore(root: storageRoot)
    }

    func details(for bookId: String) async throws -> BookDetail {
        if bookId.hasPrefix(AudiobookImporter.idPrefix),
           let data = await files.readDetail(bookId: bookId),
           let local = await Self.decodeDetail(data) {
            return local
        }
        do {
            return try await api.fetchBookDetails(for: bookId)
        } catch {
            if let data = await files.readDetail(bookId: bookId),
               let cached = await Self.decodeDetail(data) {
                return cached
            }
            throw error
        }
    }

    @concurrent
    private static func decodeDetail(_ data: Data) async -> BookDetail? {
        try? JSONDecoder().decode(BookDetail.self, from: data)
    }
}
