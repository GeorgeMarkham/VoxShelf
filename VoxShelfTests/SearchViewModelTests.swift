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
        let languages: [String] = model.availableLanguages
        #expect(languages == Array(Set(languages)).sorted())
        #expect(languages.contains("German"))
        #expect(languages.contains("Spanish"))
    }

    @Test func languageFilterMatchesOnlyThatLanguage() async {
        let model = await loadedModel()
        model.selectedLanguage = "English"
        #expect(model.filteredResults.map(\.id) == ["1", "3"])
        #expect(model.activeFilterCount == 1)
    }

    @Test func resetFiltersRestoresAll() async {
        let model = await loadedModel()
        model.selectedLanguage = "French"
        model.resetFilters()
        #expect(model.selectedLanguage == nil)
        #expect(model.filteredResults.count == 4)
    }

    @Test func errorShowsMessage() async {
        let client = MockHTTPClient(body: "", status: 200, shouldThrow: true)
        let model = SearchViewModel(api: LibriVoxAPI(httpClient: client))
        model.query = "x"
        await model.search()
        #expect(model.errorMessage != nil)
    }
}
