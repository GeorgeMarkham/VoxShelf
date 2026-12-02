import Testing
import Foundation
@testable import VoxShelf

struct MockHTTPClient: HTTPClientProtocol {
    let body: String
    let status: Int
    var shouldThrow: Bool = false

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        if shouldThrow { throw URLError(.notConnectedToInternet) }
        let url = request.url ?? URL(string: "https://example.com")!
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!
        return (Data(body.utf8), response)
    }
}

struct LibriVoxAPIParsingTests {
    @Test(arguments: [
        #"{"books":[{"id":"7","title":"A"}]}"#,
        #"{"books":{"0":{"id":7,"title":"A"}}}"#
    ])
    func decodesArrayAndDictionaryBooks(json: String) async throws {
        let api = LibriVoxAPI(httpClient: MockHTTPClient(body: json, status: 200))
        let books = try await api.searchBooks(matching: "a")
        #expect(books.count == 1)
        #expect(books.first?.id == "7")
    }

    @Test func httpStatusError() async {
        let api = LibriVoxAPI(httpClient: MockHTTPClient(body: "x", status: 500))
        do {
            _ = try await api.searchBooks(matching: "a")
            Issue.record("Expected error")
        } catch let error as LibriVoxAPIError {
            guard case .httpStatus(500) = error else {
                Issue.record("Wrong error \(error)")
                return
            }
        } catch {
            Issue.record("Unexpected error")
        }
    }

    @Test func malformedJSONIsDecodingError() async {
        let api = LibriVoxAPI(httpClient: MockHTTPClient(body: "not json", status: 200))
        do {
            _ = try await api.searchBooks(matching: "a")
            Issue.record("Expected error")
        } catch let error as LibriVoxAPIError {
            guard case .decodingError = error else {
                Issue.record("Wrong error \(error)")
                return
            }
        } catch {
            Issue.record("Unexpected error")
        }
    }
}
