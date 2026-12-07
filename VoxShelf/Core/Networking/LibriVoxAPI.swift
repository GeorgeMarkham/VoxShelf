import Foundation

public struct LibriVoxAPI: Sendable {
    private let httpClient: HTTPClientProtocol
    private let baseURL: String
    private let userAgent: String

    public init(
        httpClient: HTTPClientProtocol = URLSessionHTTPClient(),
        baseURL: String = "https://librivox.org/api/feed/audiobooks",
        userAgent: String = "VoxShelf-iOS/1.0"
    ) {
        self.httpClient = httpClient
        self.baseURL = baseURL
        self.userAgent = userAgent
    }

    /// Searches by title prefix and by author last name (per word), merging results.
    @concurrent
    public func searchBooks(matching query: String) async throws -> [Book] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw LibriVoxAPIError.invalidURL }

        let words: [String] = trimmed
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { $0.count >= 2 }
        // A bare title value is an exact match; a leading "^" makes it a prefix match.
        var requests: [(field: String, value: String)] = [("title", "^" + trimmed)]
        if words.count > 1 {
            for word in words {
                requests.append((field: "title", value: "^" + word))
            }
        }
        for word in words {
            requests.append((field: "author", value: word))
        }

        var merged: [Book] = []
        var seen = Set<String>()
        var firstError: Error?
        var successes = 0

        // Fire all field searches concurrently instead of one after another.
        let planned: [(field: String, value: String)] = requests
        let outcomes: [(Int, Result<[Book], Error>)] = await withTaskGroup(
            of: (Int, Result<[Book], Error>).self
        ) { group in
            for (offset, request) in planned.enumerated() {
                group.addTask {
                    do {
                        let found = try await self.searchField(request.field, value: request.value)
                        return (offset, .success(found))
                    } catch {
                        return (offset, .failure(error))
                    }
                }
            }
            var collected: [(Int, Result<[Book], Error>)] = []
            for await item in group { collected.append(item) }
            return collected
        }
        if Task.isCancelled { throw CancellationError() }

        for (offset, outcome) in outcomes.sorted(by: { $0.0 < $1.0 }) {
            let request = planned[offset]
            do {
                var books = try outcome.get()
                successes += 1
                if request.field == "title" && words.count > 1 {
                    books = books.filter { book in
                        let haystack = (book.title + " " + book.authorSummary).lowercased()
                        return words.allSatisfy { haystack.contains($0.lowercased()) }
                    }
                }
                for book in books where seen.insert(book.id).inserted {
                    merged.append(book)
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                if firstError == nil { firstError = error }
            }
        }

        if successes == 0, let firstError { throw firstError }
        return merged
    }

    @concurrent
    private func searchField(_ field: String, value: String) async throws -> [Book] {
        guard let encoded = value.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "\(baseURL)/\(field)/\(encoded)/coverart/1/limit/500/format/json") else {
            throw LibriVoxAPIError.invalidURL
        }
        do {
            let data = try await performGET(url: url)
            return try parseBooks(from: data)
        } catch LibriVoxAPIError.httpStatus(404) {
            return []
        }
    }

    @concurrent
    public func fetchBookDetails(for bookId: String) async throws -> BookDetail {
        let trimmedId = bookId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedId.isEmpty,
              let encodedId = trimmedId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "\(baseURL)/id/\(encodedId)/extended/1/coverart/1/format/json") else {
            throw LibriVoxAPIError.invalidURL
        }

        let data = try await performGET(url: url)
        return try parseBookDetail(from: data)
    }

    // MARK: - Private Helpers

    private func performGET(url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 30
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await httpClient.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw CancellationError()
        } catch {
            throw LibriVoxAPIError.networkError(error.localizedDescription)
        }

        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            throw LibriVoxAPIError.httpStatus(httpResponse.statusCode)
        }

        guard !data.isEmpty else {
            throw LibriVoxAPIError.noData
        }

        return data
    }

    private func parseBooks(from data: Data) throws -> [Book] {
        do {
            let root = try JSONSerialization.jsonObject(with: data)
            guard let rootDict = root as? [String: Any],
                  let booksContainer = rootDict["books"] else {
                return []
            }

            if booksContainer is NSNull {
                return []
            }

            let normalizedData: Data
            if let booksArray = booksContainer as? [[String: Any]] {
                normalizedData = try JSONSerialization.data(withJSONObject: booksArray)
            } else if let booksDict = booksContainer as? [String: Any] {
                let values = booksDict.values.compactMap { $0 as? [String: Any] }
                normalizedData = try JSONSerialization.data(withJSONObject: values)
            } else {
                return []
            }

            let books = try JSONDecoder().decode([Book].self, from: normalizedData)
            CoverCache.shared.register(books.map { (id: $0.id, thumbnail: $0.thumbnailURL, full: $0.coverURL) })
            return books
        } catch let error as LibriVoxAPIError {
            throw error
        } catch {
            throw LibriVoxAPIError.decodingError(error.localizedDescription)
        }
    }

    private func parseBookDetail(from data: Data) throws -> BookDetail {
        do {
            let root = try JSONSerialization.jsonObject(with: data)
            guard let rootDict = root as? [String: Any],
                  let booksContainer = rootDict["books"],
                  !(booksContainer is NSNull) else {
                throw LibriVoxAPIError.noData
            }

            let selectedBook: [String: Any]?
            if let booksArray = booksContainer as? [[String: Any]] {
                selectedBook = booksArray.first
            } else if let booksDict = booksContainer as? [String: Any] {
                selectedBook = booksDict.values.compactMap { $0 as? [String: Any] }.first
            } else {
                selectedBook = nil
            }

            guard let validBook = selectedBook else {
                throw LibriVoxAPIError.noData
            }

            let bookData = try JSONSerialization.data(withJSONObject: validBook)
            let detail = try JSONDecoder().decode(BookDetail.self, from: bookData)
            CoverCache.shared.register([(id: detail.id, thumbnail: detail.thumbnailURL, full: detail.coverURL)])
            return detail
        } catch let error as LibriVoxAPIError {
            throw error
        } catch {
            throw LibriVoxAPIError.decodingError(error.localizedDescription)
        }
    }
}
