import Foundation

/// Deterministic clients used when launched with `-UITestingStubMode`.
struct StubHTTPClient: HTTPClientProtocol {
    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let url = request.url ?? URL(string: "https://librivox.org")!
        let path = url.absoluteString
        let json: String
        if path.contains("/id/") {
            json = """
            {"books":[{"id":"1","title":"Great Expectations","description":"A young orphan rises in society.","totaltime":"18:30:00",
            "authors":[{"first_name":"Charles","last_name":"Dickens"}],
            "sections":[
            {"id":"11","section_number":"1","title":"Chapter 1","playtime":"600","listen_url":"https://example.com/1.mp3"},
            {"id":"12","section_number":"2","title":"Chapter 2","playtime":"620","listen_url":"https://example.com/2.mp3"}]}]}
            """
        } else {
            json = """
            {"books":[{"id":"1","title":"Great Expectations","totaltime":"18:30:00","language":"English",
            "authors":[{"first_name":"Charles","last_name":"Dickens"}]}]}
            """
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        return (Data(json.utf8), response)
    }
}

struct StubFileDownloadClient: FileDownloadClientProtocol {
    func downloadFile(from remoteURL: URL) async throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("stub_\(UUID().uuidString).mp3")
        try Data(repeating: 0, count: 1024).write(to: url)
        return url
    }
}
