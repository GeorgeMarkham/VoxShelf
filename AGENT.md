# AGENT.md — Building VoxShelf

Read `PLAN.md` first for full specifications, data models, UI identifiers, and test requirements. Build **VoxShelf** incrementally in **Swift 6** + **SwiftUI** + **SwiftData** across iPhone, iPhone Duo, and iPadOS.

## Included Swift 6 API Reference

Use the following API definitions as the baseline networking layer in `Sources/Core/Networking/` and `Sources/Core/Models/`:

### `LibriVoxAPIError.swift`
```swift
import Foundation

public enum LibriVoxAPIError: Error, LocalizedError, Sendable {
    case invalidURL
    case networkError(String)
    case httpStatus(Int)
    case decodingError(String)
    case noData

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Unable to build a valid LibriVox request URL."
        case .networkError(let message):
            return "Network error while contacting LibriVox: \(message)"
        case .httpStatus(let statusCode):
            return "LibriVox returned an unexpected HTTP status (\(statusCode))."
        case .decodingError(let message):
            return "Could not read LibriVox response data: \(message)"
        case .noData:
            return "No audiobook data was returned for that request."
        }
    }
}
```

### `HTTPClientProtocol.swift`
```swift
import Foundation

public protocol HTTPClientProtocol: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

public struct URLSessionHTTPClient: HTTPClientProtocol, Sendable {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await session.data(for: request)
    }
}
```

### `LibriVoxModels.swift`
```swift
import Foundation

public struct Author: Codable, Sendable, Equatable, Hashable {
    public let firstName: String?
    public let lastName: String?

    public var fullName: String {
        let combined = "\(firstName ?? "") \(lastName ?? "")"
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return combined.isEmpty ? "Unknown Author" : combined
    }

    enum CodingKeys: String, CodingKey {
        case firstName = "first_name"
        case lastName = "last_name"
    }

    public init(firstName: String?, lastName: String?) {
        self.firstName = firstName
        self.lastName = lastName
    }
}

public struct Book: Codable, Sendable, Identifiable, Equatable, Hashable {
    public let id: String
    public let title: String
    public let authors: [Author]
    public let totalTime: String?
    public let language: String?

    public var authorSummary: String {
        authors.isEmpty ? "Unknown Author" : authors.map(\.fullName).joined(separator: ", ")
    }

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case authors
        case totalTime = "totaltime"
        case language
    }

    public init(
        id: String,
        title: String,
        authors: [Author] = [],
        totalTime: String? = nil,
        language: String? = nil
    ) {
        self.id = id
        self.title = title
        self.authors = authors
        self.totalTime = totalTime
        self.language = language
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        if let stringId = try? container.decode(String.self, forKey: .id) {
            self.id = stringId
        } else if let intId = try? container.decode(Int.self, forKey: .id) {
            self.id = String(intId)
        } else {
            self.id = ""
        }

        self.title = try container.decodeIfPresent(String.self, forKey: .title) ?? "Untitled"
        self.authors = try container.decodeIfPresent([Author].self, forKey: .authors) ?? []
        self.totalTime = try container.decodeIfPresent(String.self, forKey: .totalTime)
        self.language = try container.decodeIfPresent(String.self, forKey: .language)
    }
}

public struct ChapterSection: Codable, Sendable, Identifiable, Equatable, Hashable {
    public let id: String
    public let sectionNumber: Int
    public let title: String
    public let playtimeSeconds: Int?
    public let streamURL: URL?

    enum CodingKeys: String, CodingKey {
        case id
        case sectionNumber = "section_number"
        case title
        case playtime
        case listenUrl = "listen_url"
        case filePath = "file_path"
    }

    public init(
        id: String,
        sectionNumber: Int,
        title: String,
        playtimeSeconds: Int? = nil,
        streamURL: URL? = nil
    ) {
        self.id = id
        self.sectionNumber = sectionNumber
        self.title = title
        self.playtimeSeconds = playtimeSeconds
        self.streamURL = streamURL
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        let decodedId: String
        if let s = try? container.decode(String.self, forKey: .id), !s.isEmpty {
            decodedId = s
        } else if let i = try? container.decode(Int.self, forKey: .id) {
            decodedId = String(i)
        } else {
            decodedId = UUID().uuidString
        }
        self.id = decodedId

        if let num = try? container.decode(Int.self, forKey: .sectionNumber) {
            self.sectionNumber = num
        } else if let strNum = try? container.decode(String.self, forKey: .sectionNumber), let parsed = Int(strNum) {
            self.sectionNumber = parsed
        } else {
            self.sectionNumber = 1
        }

        self.title = try container.decodeIfPresent(String.self, forKey: .title) ?? "Section \(sectionNumber)"

        if let seconds = try? container.decode(Int.self, forKey: .playtime) {
            self.playtimeSeconds = seconds
        } else if let strSeconds = try? container.decode(String.self, forKey: .playtime), let parsed = Int(strSeconds) {
            self.playtimeSeconds = parsed
        } else {
            self.playtimeSeconds = nil
        }

        let listenString = try container.decodeIfPresent(String.self, forKey: .listenUrl)
        let fallbackString = try container.decodeIfPresent(String.self, forKey: .filePath)
        let chosen = [listenString, fallbackString]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        self.streamURL = chosen.flatMap(URL.init(string:))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(sectionNumber, forKey: .sectionNumber)
        try container.encode(title, forKey: .title)
        try container.encodeIfPresent(playtimeSeconds, forKey: .playtime)
        try container.encodeIfPresent(streamURL?.absoluteString, forKey: .listenUrl)
    }
}

public struct BookDetail: Codable, Sendable, Identifiable, Equatable, Hashable {
    public let id: String
    public let title: String
    public let description: String?
    public let authors: [Author]
    public let totalTime: String?
    public let sections: [ChapterSection]

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case description
        case authors
        case totalTime = "totaltime"
        case sections
    }

    public init(
        id: String,
        title: String,
        description: String? = nil,
        authors: [Author] = [],
        totalTime: String? = nil,
        sections: [ChapterSection] = []
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.authors = authors
        self.totalTime = totalTime
        self.sections = sections
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        if let stringId = try? container.decode(String.self, forKey: .id) {
            self.id = stringId
        } else if let intId = try? container.decode(Int.self, forKey: .id) {
            self.id = String(intId)
        } else {
            self.id = ""
        }

        self.title = try container.decodeIfPresent(String.self, forKey: .title) ?? "Untitled"
        self.description = try container.decodeIfPresent(String.self, forKey: .description)
        self.authors = try container.decodeIfPresent([Author].self, forKey: .authors) ?? []
        self.totalTime = try container.decodeIfPresent(String.self, forKey: .totalTime)

        let rawSections = try container.decodeIfPresent([ChapterSection].self, forKey: .sections) ?? []
        self.sections = rawSections.enumerated().map { index, section in
            ChapterSection(
                id: section.id,
                sectionNumber: index + 1,
                title: section.title,
                playtimeSeconds: section.playtimeSeconds,
                streamURL: section.streamURL
            )
        }
    }
}
```

### `LibriVoxAPI.swift`
```swift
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

    public func searchBooks(matching query: String) async throws -> [Book] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "\(baseURL)/title/\(encoded)/format/json") else {
            throw LibriVoxAPIError.invalidURL
        }

        let data = try await performGET(url: url)
        return try parseBooks(from: data)
    }

    public func fetchBookDetails(for bookId: String) async throws -> BookDetail {
        let trimmedId = bookId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedId.isEmpty,
              let encodedId = trimmedId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "\(baseURL)/id/\(encodedId)/extended/1/format/json") else {
            throw LibriVoxAPIError.invalidURL
        }

        let data = try await performGET(url: url)
        return try parseBookDetail(from: data)
    }

    // MARK: - Private Helpers

    private func performGET(url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await httpClient.data(for: request)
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
                // LibriVox sometimes returns {"error": "No books found"} without a "books" key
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

            return try JSONDecoder().decode([Book].self, from: normalizedData)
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
            return try JSONDecoder().decode(BookDetail.self, from: bookData)
        } catch let error as LibriVoxAPIError {
            throw error
        } catch {
            throw LibriVoxAPIError.decodingError(error.localizedDescription)
        }
    }
}
```

## Operating Rules

1. **Work milestone by milestone** (Milestones 1 through 8 in `PLAN.md`). Do not move on until the current step compiles with zero Swift 6 warnings/errors and passes its tests.
2. **Preserve architectural boundaries:**
   * Keep networking (`LibriVoxAPI`, `HTTPClientProtocol`, `LibriVoxAPIError`), offline downloads (`OfflineDownloadService`, `FileDownloadClientProtocol`), audio playback (`AudiobookPlayerService`, `AudioPlayerProtocol`), and SwiftData persistence (`LibraryStore` + `@Model` records) decoupled from SwiftUI views.
   * Keep `@Model` classes (`PlaybackProgressRecord`, `SavedBookRecord`, `DownloadedChapterRecord`) isolated to `@MainActor` via `LibraryStore`; pass `Sendable` values/IDs across async boundaries.
3. **Follow the design philosophy (Native, Accessibility Focused, Natural, Minimal):**
   * Use semantic SwiftUI fonts and colors; support Dynamic Type without fixed text heights or clipping.
   * Provide VoiceOver labels/values, `44x44` pt minimum touch targets, `accessibilityReduceMotion` support, and all `.accessibilityIdentifier(...)` tags listed in `PLAN.md`.
   * Keep UI focused on search, saving, downloading, chapters, resume, and playback—no extra chrome or settings bloat.
4. **Follow iPhone Duo & iPadOS rules:**
   * Use `NavigationSplitView` (`navigationSplitViewStyle(.balanced)`) with `@Environment(\.horizontalSizeClass)` so compact/outer displays push a single column and regular/inner/iPad displays show split columns while preserving state across pose changes.
   * Always provide both icon and title (`Label`) plus `.visibilityPriority(...)` on `.toolbar` actions so vertical toolbars and overflow menus render properly.
   * Keep controls out of reserved regions (cameras/hinge) and use `ArrangementView` inside `NowPlayingView` (never inside `NavigationSplitView`, `List`, or `ScrollView`).
5. **Support offline downloads & exact resume:**
   * Download chapters into `<storageRoot>/OfflineAudiobooks/<bookId>/`, record them in SwiftData (`DownloadedChapterRecord`), play local files first before remote URLs, and support deleting downloads cleanly.
   * Persist `PlaybackProgressRecord` (`bookId`, `sectionIndex`, `elapsedSeconds`, `totalSectionSeconds`, `updatedAt`) on a 5-second timer, pause, seek, chapter advance, and `scenePhase` backgrounding; seek on resume.

## Testing & Verification

* **Swift Testing (`import Testing`):** Write unit and integration tests using in-memory SwiftData `ModelContainer` instances and mock HTTP/download/player protocols.
* **XCUITest:** Support `-UITestingStubMode` for deterministic UI tests covering search/play, offline download/delete, and resume across relaunch.
* **Build Gate:** Run `xcodebuild test` across iPhone, iPhone Duo, and iPad simulators and resolve all compiler warnings and test failures before finishing.