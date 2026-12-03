import Foundation
import Observation

@MainActor @Observable
final class SearchViewModel {
    var query: String = ""
    private(set) var results: [Book] = []
    private(set) var isLoading: Bool = false
    private(set) var errorMessage: String?
    private(set) var hasSearched: Bool = false
    private(set) var lastSearchedQuery: String = ""

    @ObservationIgnored private let api: LibriVoxAPI

    init(api: LibriVoxAPI) {
        self.api = api
    }

    func search() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        lastSearchedQuery = trimmed
        guard !trimmed.isEmpty else {
            results = []
            errorMessage = nil
            hasSearched = false
            isLoading = false
            return
        }
        isLoading = true
        errorMessage = nil
        do {
            let found = try await api.searchBooks(matching: trimmed)
            results = found
        } catch {
            if Task.isCancelled || error is CancellationError || (error as? URLError)?.code == .cancelled {
                return
            }
            results = []
            errorMessage = "We couldn't reach the audiobook catalog. Check your connection and try again."
        }
        hasSearched = true
        isLoading = false
    }
}
