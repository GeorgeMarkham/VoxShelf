import Testing
import Foundation
@testable import VoxShelf

@MainActor
struct SearchViewModelTests {
    @Test func populatesResults() async {
        let json = #"{"books":[{"id":"1","title":"Bleak House"}]}"#
        let model = SearchViewModel(api: LibriVoxAPI(httpClient: MockHTTPClient(body: json, status: 200)))
        model.query = "Dickens"
        await model.search()
        #expect(model.results.count == 1)
        #expect(model.isLoading == false)
        #expect(model.errorMessage == nil)
    }

    @Test func emptyQueryClearsResults() async {
        let model = SearchViewModel(api: LibriVoxAPI(httpClient: MockHTTPClient(body: "", status: 200)))
        model.query = "   "
        await model.search()
        #expect(model.results.isEmpty)
        #expect(model.hasSearched == false)
    }

    private static let filterJSON = """
    {"books":[
    {"id":"1","title":"Short English","totaltime":"1:30:00","language":"English"},
    {"id":"2","title":"Medium French","totaltime":"5:00:00","language":"French"},
    {"id":"3","title":"Long English","totaltime":"12:15:00","language":"English"},
    {"id":"4","title":"Unknown Length","language":"German"}]}
    """

    private func loadedModel() async -> SearchViewModel {
        let model = SearchViewModel(api: LibriVoxAPI(httpClient: MockHTTPClient(body: Self.filterJSON, status: 200)))
        model.query = "any"
        await model.search()
        return model
    }

    @Test func noFiltersReturnsAll() async {
        let model = await loadedModel()
        #expect(model.filteredResults.count == 4)
        #expect(model.activeFilterCount == 0)
    }

    @Test func availableLanguagesAreUniqueAndSorted() async {
        let model = await loadedModel()
        #expect(model.availableLanguages == ["English", "French", "German"])
    }

    @Test func languageFilterMatchesOnlyThatLanguage() async {
        let model = await loadedModel()
        model.selectedLanguage = "English"
        #expect(model.filteredResults.map(\.id) == ["1", "3"])
        #expect(model.activeFilterCount == 1)
    }

    @Test func lengthFilterBuckets() async {
        let model = await loadedModel()
        model.lengthFilter = .short
        #expect(model.filteredResults.map(\.id) == ["1"])
        model.lengthFilter = .medium
        #expect(model.filteredResults.map(\.id) == ["2"])
        model.lengthFilter = .long
        #expect(model.filteredResults.map(\.id) == ["3"])
    }

    @Test func lengthFilterHidesMissingTime() async {
        let model = await loadedModel()
        model.lengthFilter = .short
        #expect(!model.filteredResults.contains { $0.id == "4" })
    }

    @Test func filtersCombine() async {
        let model = await loadedModel()
        model.selectedLanguage = "English"
        model.lengthFilter = .long
        #expect(model.filteredResults.map(\.id) == ["3"])
        #expect(model.activeFilterCount == 2)
    }

    @Test func resetFiltersRestoresAll() async {
        let model = await loadedModel()
        model.selectedLanguage = "French"
        model.lengthFilter = .long
        model.resetFilters()
        #expect(model.selectedLanguage == nil)
        #expect(model.lengthFilter == .any)
        #expect(model.filteredResults.count == 4)
    }

    @Test(arguments: [
        ("2:59:59", LengthFilter.short, true),
        ("3:00:00", LengthFilter.medium, true),
        ("10:00:00", LengthFilter.medium, true),
        ("10:00:01", LengthFilter.long, false),
        ("10:01:00", LengthFilter.long, true),
        ("garbage", LengthFilter.short, false),
        ("", LengthFilter.medium, false)
    ])
    func lengthMatching(time: String, filter: LengthFilter, expected: Bool) {
        #expect(filter.matches(time) == expected)
    }

    @Test func anyLengthMatchesNil() {
        #expect(LengthFilter.any.matches(nil))
        #expect(!LengthFilter.short.matches(nil))
    }

    @Test func errorShowsMessage() async {
        let client = MockHTTPClient(body: "", status: 200, shouldThrow: true)
        let model = SearchViewModel(api: LibriVoxAPI(httpClient: client))
        model.query = "x"
        await model.search()
        #expect(model.errorMessage != nil)
    }
}
