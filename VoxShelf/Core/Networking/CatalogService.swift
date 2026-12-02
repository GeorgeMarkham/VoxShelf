import Foundation
import Observation

/// Wraps `LibriVoxAPI` for the UI and falls back to book details cached by offline downloads.
@MainActor @Observable
final class CatalogService {
    @ObservationIgnored let api: LibriVoxAPI
    @ObservationIgnored private let storageRoot: URL

    init(api: LibriVoxAPI, storageRoot: URL) {
        self.api = api
        self.storageRoot = storageRoot
    }

    func details(for bookId: String) async throws -> BookDetail {
        do {
            return try await api.fetchBookDetails(for: bookId)
        } catch {
            if let cached = OfflineStorage.cachedDetail(root: storageRoot, bookId: bookId) {
                return cached
            }
            throw error
        }
    }
}
