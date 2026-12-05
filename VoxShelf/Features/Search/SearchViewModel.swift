import Foundation
import Observation

enum LengthFilter: String, CaseIterable, Identifiable {
    case any = "Any length"
    case short = "Under 3 hours"
    case medium = "3–10 hours"
    case long = "Over 10 hours"

    var id: String { rawValue }

    func matches(_ time: String?) -> Bool {
        if self == .any { return true }
        guard let time else { return false }
        let parts: [Int] = time.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 3 else { return false }
        let hours: Double = Double(parts[0]) + Double(parts[1]) / 60.0
        switch self {
        case .any: return true
        case .short: return hours < 3
        case .medium: return hours >= 3 && hours <= 10
        case .long: return hours > 10
        }
    }
}

@MainActor @Observable
final class SearchViewModel {
    var query: String = ""
    var selectedLanguage: String?
    var lengthFilter: LengthFilter = .any

    var availableLanguages: [String] {
        let all: [String] = results.compactMap { $0.language?.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return Array(Set(all)).sorted()
    }

    var activeFilterCount: Int {
        (selectedLanguage == nil ? 0 : 1) + (lengthFilter == .any ? 0 : 1)
    }

    var filteredResults: [Book] {
        results.filter { book in
            if let lang = selectedLanguage,
               (book.language ?? "").trimmingCharacters(in: .whitespaces) != lang { return false }
            return lengthFilter.matches(book.totalTime)
        }
    }

    func resetFilters() {
        selectedLanguage = nil
        lengthFilter = .any
    }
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
