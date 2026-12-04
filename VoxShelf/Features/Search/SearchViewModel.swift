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
    @ObservationIgnored private var generation: Int = 0

    init(api: LibriVoxAPI) {
        self.api = api
    }

    func search() async {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        generation += 1
        let token = generation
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
            // A newer search owns the UI state now; don't overwrite it.
            guard token == generation else { return }
            results = found
        } catch {
            guard token == generation else { return }
            if Task.isCancelled || error is CancellationError || (error as? URLError)?.code == .cancelled {
                // Reset so the same query can be searched again instead of a stuck spinner.
                isLoading = false
                lastSearchedQuery = ""
                return
            }
            results = []
            errorMessage = "We couldn't reach the audiobook catalog. Check your connection and try again."
        }
        hasSearched = true
        isLoading = false
    }
}
