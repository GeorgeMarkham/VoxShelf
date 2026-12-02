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

    @Test func errorShowsMessage() async {
        let client = MockHTTPClient(body: "", status: 200, shouldThrow: true)
        let model = SearchViewModel(api: LibriVoxAPI(httpClient: client))
        model.query = "x"
        await model.search()
        #expect(model.errorMessage != nil)
    }
}
