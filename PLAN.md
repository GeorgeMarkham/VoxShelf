# VoxShelf — iOS, iPhone Duo & iPadOS Public Domain Audiobook App Blueprint

A complete architectural specification and agentic build plan for a modern **Swift 6 + SwiftUI + SwiftData** universal iOS, iPhone Duo, and iPadOS audiobook client powered by the **LibriVox API**, featuring adaptive `NavigationSplitView` layouts across compact outer displays, foldable/unfolded inner displays, and iPad multitasking, offline audiobook downloading with automatic local playback fallback, exact resume-position tracking, background audio playback, **Swift Testing** unit/integration suites, and **XCUITest** end-to-end UI tests.

---

## 1. Product Concept & Core Features

**VoxShelf** is a quiet, dependable universal audiobook player for iPhone, iPhone Duo, and iPad—built for discovering, downloading, saving, and streaming public domain audiobooks from LibriVox seamlessly across every screen size, network condition, and foldable device pose.

### Core Capabilities
1. **Universal Adaptive Navigation (`NavigationSplitView`):**
   * **iPhone & iPhone Duo Outer Display (Compact Width):** Automatically collapses `NavigationSplitView` into a single-column push stack (`BookSidebarView` $\rightarrow$ `BookDetailView`) while respecting vertical side-aligned system bars and safe areas on iPhone Duo's outer display.
   * **iPhone Duo Inner Display & iPad (Regular Width — Open, Partially Folded, Split View & Stage Manager):** Expands `NavigationSplitView` into a side-by-side split layout (`BookSidebarView` on the left, `BookDetailView` on the right) that automatically adjusts column widths and margins around the center folding region.
2. **Catalog Search & Discovery:**
   * Search LibriVox audiobooks by title keyword or author.
   * View clean book metadata (title, authors, language, total runtime, synopsis, and chapter breakdown).
3. **Offline Audiobook Downloads & Local Playback:**
   * Download an entire audiobook (all chapter MP3 files) to local app storage (`Application Support/OfflineAudiobooks/<bookId>/`) with real-time per-book download progress, cancellation/retry support, and storage usage reporting.
   * Seamlessly play local downloaded MP3 files when available—even in airplane mode or with zero network connectivity—and stream remote MP3 URLs only when a chapter is not cached locally.
   * Delete downloaded audio for a book cleanly from `BookDetailView` (removing local files and updating SwiftData records).
4. **Streaming & Offline Audio Player (`AVFoundation` & `MediaPlayer`):**
   * Play local downloaded chapter files or stream remote MP3 chapter URLs via `AVPlayer`.
   * Support background audio playback (`AVAudioSession.Category.playback`), interruption/route-change handling, lock-screen metadata (`MPNowPlayingInfoCenter`), remote commands (`MPRemoteCommandCenter`), play/pause, `+/- 15s` skip controls, timeline scrubbing, playback speed control (`1.0x`, `1.25x`, `1.5x`, `2.0x`), and hardware keyboard shortcuts (`Space`, `Cmd + [`, `Cmd + ]`).
5. **Adaptive Mini-Player & Full Now Playing Sheet:**
   * Compact bottom bar on compact screens / floating inset bar in regular width that expands into `NowPlayingView` (adapting cleanly to partially folded postures via `ArrangementView` where appropriate, without overlapping the hinge).
6. **Exact Resume-Position Tracking ("Continue Listening"):**
   * Automatically records the user's exact chapter (`sectionIndex`) and timestamp (`elapsedSeconds`) per book in **SwiftData** across both streamed and offline sessions.
   * Surfaces a **"Continue Listening"** card at the top of the sidebar/home view for the most recently played book and a **"Resume Chapter X • MM:SS"** primary button on book detail screens.
7. **Saved Library & Offline Downloads (`SwiftData`):**
   * Bookmark books and track offline download state/file paths in SwiftData for quick access and offline listening.

---

## 2. Design Philosophy: Native, Accessibility Focused, Natural, Minimal

VoxShelf is designed to feel like a first-class, distraction-free companion built specifically for Apple platforms—prioritizing clarity, low cognitive load, and effortless listening over visual clutter.

### 2.1 Native (iPhone, iPhone Duo & iPad Idioms)
* **Adaptive `NavigationSplitView`:** Use `NavigationSplitView` with `List(selection: $selectedBook)` in the sidebar so selection highlights natively on regular displays (iPad and unfolded iPhone Duo) while pushing cleanly on compact displays (standard iPhone and closed iPhone Duo), plus an informative `ContentUnavailableView` placeholder in the detail column before a book is chosen.
* **Size-Class & Pose Responsiveness:** Drive layout adaptations with `@Environment(\.horizontalSizeClass)` and `@Environment(\.verticalSizeClass)` rather than hardcoding `userInterfaceIdiom` or screen dimensions, ensuring seamless continuity across closed, partially folded, fully open, Split View, and Stage Manager states.
* **System Vertical Bars & Reserved Regions:** Rely on standard SwiftUI navigation containers (`NavigationSplitView`, `.toolbar`) with both icons and titles (`Label`) so iPhone Duo automatically places toolbars on the vertical edge when appropriate and keeps content clear of camera occlusions and the folding hinge.
* **System Audio, Offline Storage & Pointer Support:** Honor `AVAudioSession`, `MPNowPlayingInfoCenter`, `MPRemoteCommandCenter`, file-exclusion/storage-cleanliness conventions for downloaded audio, and iPadOS pointer hover effects (`.hoverEffect(.highlight)`).

### 2.2 Accessibility Focused
* **Dynamic Type Without Clipping:** Avoid fixed heights or rigid horizontal stacks on text rows and player controls; ensure titles, author names, durations, download states, and resume labels wrap cleanly at accessibility text sizes across narrow outer displays, folded halves, and wide iPad panes.
* **VoiceOver Clarity & Grouping:** Provide concise, context-rich `.accessibilityLabel(...)`, `.accessibilityValue(...)` (such as chapter progress, download percentage, or remaining time), and `.accessibilityHint(...)` where actions are non-obvious. Combine related metadata elements so VoiceOver reads each book or chapter row as a cohesive item.
* **Touch Targets, Contrast & Reduced Motion:** Keep interactive controls at least `44x44` pt, maintain strong contrast in both light and dark mode, keep controls out of the center folding region where tapping is difficult, and respect `@Environment(\.accessibilityReduceMotion)` when presenting player sheets or progress transitions.

### 2.3 Natural
* **Continuous Thread Across Poses, Networks & Sessions:** Opening or closing iPhone Duo, switching from iPhone to iPad, moving into offline mode with a downloaded book, or resuming hours later preserves navigation selection, playback state, and exact chapter/timestamp progress without interruption.
* **Calm Pacing & Clear Feedback:** Keep transitions smooth and unhurried. Present plain-language messages when network requests or downloads fail or a chapter stream is unavailable, paired with straightforward retry actions rather than technical jargon.
* **Human-Scaled Details:** Format durations, remaining time, file sizes, and chapter titles clearly so scanning or downloading a long classic novel feels intuitive.

### 2.4 Minimal
* **Content Over Chrome:** Keep the search/library sidebar, book detail pane, and player focused on what matters—finding a book, downloading or choosing a chapter, and controlling playback—without promotional banners, feeds, or unnecessary settings screens.
* **Progressive Disclosure:** Keep the mini-player compact during browsing and reveal secondary controls (such as playback speed, scrub bar, download actions, and full book description) in the expanded player or detail pane.
* **Scoped Data Model:** Persist only what directly serves the user's listening and offline flow—saved books, offline chapter records, and exact playback progress in `SwiftData`—avoiding speculative tables or unused state.

---

## 3. iPhone Duo Guidelines & Technical Integration Notes

Based on Apple's **Designing for iPhone Duo** (HIG) and **Preparing your app for iPhone Duo** technical documentation, VoxShelf incorporates the following concrete architectural and UI rules:

### 3.1 Dual Displays, Poses & Continuous State
* **Outer Display vs. Inner Display:** iPhone Duo features a compact outer display (wider/shorter aspect ratio with an always-visible outer camera in the corner) and a large foldable inner display (with an inner under-display camera that only becomes a reserved region when active, plus a conditional center hinge/folding region when partially folded).
* **Seamless Continuity Across Poses:** Users hold iPhone Duo closed, partially folded like a book, standing on its edges, or fully open in portrait/landscape and Split View multitasking. Never reinvent the UI per pose—keep navigation state (`selectedBook`), search queries, active downloads, and active `AVPlayer` playback continuous as `horizontalSizeClass` transitions between `.compact` (outer display) and `.regular` (inner display).
* **Avoid Extreme Layout Shifts:** Favor smooth, proportional adjustments over hiding or relocating primary controls between poses so users do not have to relearn where actions live.

### 3.2 `NavigationSplitView` & `ArrangementView` Usage
* **Split View Behavior on iPhone Duo:** `NavigationSplitView` automatically expands into side-by-side panes on the inner display and collapses to a single column on the outer display, while automatically adjusting column widths and margins to accommodate the center fold.
* **When to Use `ArrangementView`:**
  * Use SwiftUI's `ArrangementView` (`.arrangementViewStyle(.split)` or `.arrangementViewStyle(.overlay)`) inside non-scrolling, self-contained visual layouts—such as `NowPlayingView`—to place artwork/book summary on one side of the fold and playback transport controls on the other when partially folded.
  * **Important Guardrail:** Never place `ArrangementView` inside a `NavigationSplitView` column, `List`, or `ScrollView` where splitting could clip scrollable content. Keep navigation containers outside of arrangement views.

### 3.3 Vertical Controls & Toolbar Organization
* **System Vertical Axis Placement:** On iPhone Duo's outer display (and in landscape/trailing detail panes on the inner display), the system automatically moves navigation bars and toolbars onto the vertical side edge to preserve vertical reading height and align with the outer camera.
* **Use Standard Containers & Placements:**
  * Attach `.toolbar` directly to views inside `NavigationSplitView` / `NavigationStack` rather than building custom horizontal bar views.
  * Note that in a multi-column `NavigationSplitView`, the system shows bars horizontally in the sidebar/content column and vertically in the detail view.
  * Reserve the top of the vertical bar for primary navigation (`Back` / `Close` via `.cancellationAction`), followed by prominent actions (`.topBarPinnedTrailing` for `Done`), and group related items with `ToolbarItemGroup` without manual fixed spacers.
* **Provide Both Icon & Title (`Label`):** Every toolbar item (e.g., Bookmark/Save toggle, Download book action) must specify both an SF Symbol icon and a text title (`Label("Save", systemImage: "bookmark")`, `Label("Download", systemImage: "arrow.down.circle")`). iPhone Duo renders the icon when placed vertically, uses the icon/title horizontally, and uses both icon + title in overflow menus—text-only buttons will not render vertically.
* **Priority & Overflow:** Assign `.visibilityPriority(...)` to important toolbar actions so less-frequent items overflow gracefully from bottom to top into the system `ToolbarOverflowMenu` (reserving the ellipsis icon exclusively for system overflow).
* **Environment & Sheet Placement Awareness:**
  * Read `@Environment(\.toolbarVerticalEdge)` if custom layout padding needs to account for asymmetric vertical bars.
  * On sheets (`NowPlayingView`), configure `.presentationPlacement(...)` / `.toolbarVerticalBehavior(...)` as needed so sheet toolbars remain ergonomic across inner and outer displays.

### 3.4 Reserved Regions (Camera Occlusions & Folding Divisions)
* **Framework Automatic Handling:** Standard SwiftUI containers (`NavigationSplitView`, `List`, `.sheet`, alerts, context menus) automatically avoid the outer camera occlusion, active inner camera occlusion, and active folding division.
* **Custom Layout Safety (`ReservedRegion`):** For any custom layout or non-standard chrome (such as a floating `MiniPlayerView`), inspect `GeometryProxy.reservedRegions(kind:options:layoutDirectionBehavior:)` (or rely on `.safeAreaInset(edge: .bottom)` and standard layout margins) so interactive buttons never sit inside the active center hinge region or under a camera cutout.
* **Container-Relative Sizing:** Always size views relative to their containing bounds or safe areas—never hardcode screen widths or `UIScreen.main.bounds`.

---

## 4. Offline Audiobook Download Architecture

To support reliable offline listening without bloating memory or dropping progress:

1. **Local Storage Directory Layout:**
   * Store downloaded chapter MP3 files inside a dedicated folder under Application Support (`Application Support/OfflineAudiobooks/<bookId>/chapter_<index>.mp3`), created via an injectable `FileManager` / storage root URL so unit tests can run in a temporary directory without touching shared state.
2. **Download Manager (`OfflineDownloadService` — `@MainActor @Observable`):**
   * Accepts a `BookDetail` and downloads all chapter sections sequentially (or with bounded concurrency) using `FileDownloadClientProtocol`.
   * Publishes observable per-book download state (`notDownloaded`, `downloading(progress: Double)`, `downloaded(chapterCount: Int, totalBytes: Int64)`, `failed(reason: String)`).
   * Supports `downloadBook(_ detail: BookDetail)`, `cancelDownload(bookId: String)`, and `deleteDownload(bookId: String)` (removing local files and updating SwiftData records).
3. **SwiftData Offline Tracking (`DownloadedChapterRecord`):**
   * Persists downloaded chapter metadata (`chapterKey`, `bookId`, `bookTitle`, `sectionIndex`, `relativeFilePath`, `fileBytes`, `downloadedAt`) in SwiftData so the app immediately knows which chapters are available offline across app relaunches and device pose changes—even when offline.
4. **Local-First Playback Resolution:**
   * When `AudiobookPlayerService` loads a chapter (`sectionIndex`), it first checks `LibraryStore` for a `DownloadedChapterRecord` for `(bookId, sectionIndex)` and verifies the file exists on disk at `<storageRoot>/<relativeFilePath>`.
   * If the local file exists, `AudiobookPlayerService` loads that local file URL (`isPlayingOffline = true`); if not, it falls back to the remote `listenUrl` / `filePath` stream URL (`isPlayingOffline = false`).

---

## 5. Technology Stack & Architectural Standards

* **Deployment Targets:** Universal iOS, iPhone Duo & iPadOS (`TARGETED_DEVICE_FAMILY = "1,2"`, built with the latest Xcode SDK to utilize full screen space under the status bar and camera on iPhone Duo).
* **Language:** Swift 6 (`SWIFT_VERSION = 6.0`) with strict concurrency (`Sendable`, `@MainActor`, `async/await`).
* **UI Framework:** SwiftUI using `NavigationSplitView`, `ArrangementView` (for `NowPlayingView`), `@Observable` view models (`Observation` framework), `@Environment(\.horizontalSizeClass)`, `@Environment(\.toolbarVerticalEdge)`, semantic typography/colors, Dynamic Type layouts, and VoiceOver modifiers.
* **Persistence:** **SwiftData** (`@Model`, `ModelContainer`, `ModelContext`, `FetchDescriptor`, `#Predicate`) backed by a SQLite store (or an in-memory `ModelConfiguration(isStoredInMemoryOnly: true)` container in unit tests).
* **Audio & Download Engines:** `AVFoundation` (`AVPlayer`, `AVPlayerItem`, `AVAudioSession`), `MediaPlayer` (`MPNowPlayingInfoCenter`, `MPRemoteCommandCenter`), and `URLSession` file downloads with local file resolution.
* **Unit & Integration Tests:** Apple **Swift Testing** (`import Testing`, `@Test`, `#expect`, `#require`, parameterized tests).
* **End-to-End UI Tests:** **XCUITest** (`XCTest` UI testing target) covering **iPhone**, **iPhone Duo** (outer/inner/folded poses via Xcode Device Hub / Simulators), and **iPad** destinations with launch-argument stub injection.

---

## 6. Project Folder & Module Layout

Structure the repository so core logic (Models, Networking, Audio, Offline Downloads, SwiftData Persistence) is cleanly separated and testable:

```text
VoxShelf/
├── VoxShelf.xcodeproj (or Package.swift + App Target)
├── Sources/
│   ├── Core/
│   │   ├── Models/
│   │   │   ├── LibriVoxModels.swift
│   │   │   └── DownloadState.swift
│   │   ├── Networking/
│   │   │   ├── LibriVoxAPIError.swift
│   │   │   ├── HTTPClientProtocol.swift
│   │   │   └── LibriVoxAPI.swift
│   │   ├── Audio/
│   │   │   ├── AudioPlayerProtocol.swift
│   │   │   └── AudiobookPlayerService.swift
│   │   ├── Downloads/
│   │   │   ├── FileDownloadClientProtocol.swift
│   │   │   └── OfflineDownloadService.swift
│   │   └── Persistence/
│   │       ├── PlaybackProgressRecord.swift
│   │       ├── SavedBookRecord.swift
│   │       ├── DownloadedChapterRecord.swift
│   │       └── LibraryStore.swift
│   ├── Features/
│   │   ├── Root/
│   │   │   └── RootSplitView.swift
│   │   ├── Search/
│   │   │   ├── SearchViewModel.swift
│   │   │   └── BookSidebarView.swift
│   │   ├── Detail/
│   │   │   ├── BookDetailViewModel.swift
│   │   │   ├── BookDetailView.swift
│   │   │   └── EmptyDetailPlaceholderView.swift
│   │   └── Player/
│   │       ├── MiniPlayerView.swift
│   │       └── NowPlayingView.swift
│   └── App/
│       └── VoxShelfApp.swift
├── Tests/
│   ├── VoxShelfTests/
│   │   ├── LibriVoxAPIParsingTests.swift
│   │   ├── SearchViewModelTests.swift
│   │   ├── LibraryStoreSwiftDataTests.swift
│   │   ├── OfflineDownloadTests.swift
│   │   └── PlaybackResumeTests.swift
│   └── VoxShelfUITests/
│       └── AudiobookFlowUITests.swift
├── AGENT.md
└── PLAN.md
```

---

## 7. Swift 6 API & Transfer Model Implementation

The networking error enum, injectable HTTP client protocol, `Sendable`/`Hashable` transfer models, and `LibriVoxAPI` client are defined below for Swift 6 strict concurrency.

### 7.1 `LibriVoxAPIError.swift`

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

### 7.2 `HTTPClientProtocol.swift`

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

### 7.3 `LibriVoxModels.swift`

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

### 7.4 `LibriVoxAPI.swift`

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

---

## 8. SwiftData Entities & Persistence Contracts

### 8.1 SwiftData `@Model` Entities
Define SwiftData models in `Sources/Core/Persistence/` (note that `@Model` classes are not `Sendable` by default; keep `@MainActor` isolation on `LibraryStore` and pass `Sendable` values or IDs across async boundaries):

```swift
import Foundation
import SwiftData

@Model
final class PlaybackProgressRecord {
    @Attribute(.unique) var bookId: String
    var bookTitle: String
    var sectionIndex: Int
    var sectionTitle: String
    var elapsedSeconds: Double
    var totalSectionSeconds: Double?
    var updatedAt: Date

    init(
        bookId: String,
        bookTitle: String,
        sectionIndex: Int,
        sectionTitle: String,
        elapsedSeconds: Double,
        totalSectionSeconds: Double? = nil,
        updatedAt: Date = .now
    ) {
        self.bookId = bookId
        self.bookTitle = bookTitle
        self.sectionIndex = sectionIndex
        self.sectionTitle = sectionTitle
        self.elapsedSeconds = elapsedSeconds
        self.totalSectionSeconds = totalSectionSeconds
        self.updatedAt = updatedAt
    }

    var progressFraction: Double {
        guard let total = totalSectionSeconds, total > 0 else { return 0 }
        return min(max(elapsedSeconds / total, 0), 1)
    }
}

@Model
final class SavedBookRecord {
    @Attribute(.unique) var bookId: String
    var title: String
    var authorsSummary: String
    var totalTime: String?
    var savedAt: Date

    init(
        bookId: String,
        title: String,
        authorsSummary: String,
        totalTime: String? = nil,
        savedAt: Date = .now
    ) {
        self.bookId = bookId
        self.title = title
        self.authorsSummary = authorsSummary
        self.totalTime = totalTime
        self.savedAt = savedAt
    }
}

@Model
final class DownloadedChapterRecord {
    @Attribute(.unique) var chapterKey: String
    var bookId: String
    var bookTitle: String
    var sectionIndex: Int
    var relativeFilePath: String
    var fileBytes: Int64
    var downloadedAt: Date

    init(
        bookId: String,
        bookTitle: String,
        sectionIndex: Int,
        relativeFilePath: String,
        fileBytes: Int64,
        downloadedAt: Date = .now
    ) {
        self.chapterKey = "\(bookId)_\(sectionIndex)"
        self.bookId = bookId
        self.bookTitle = bookTitle
        self.sectionIndex = sectionIndex
        self.relativeFilePath = relativeFilePath
        self.fileBytes = fileBytes
        self.downloadedAt = downloadedAt
    }
}
```

### 8.2 `LibraryStore` (`@MainActor @Observable`)
* Initialized with a `ModelContainer` (defaulting to the app's persistent SwiftData container with `Schema([PlaybackProgressRecord.self, SavedBookRecord.self, DownloadedChapterRecord.self])`, or an in-memory `ModelContainer` configured with `ModelConfiguration(isStoredInMemoryOnly: true)` in unit tests).
* Uses `modelContainer.mainContext` (`ModelContext`) with `FetchDescriptor` and `#Predicate`:
  * **Resume Progress:**
    * `saveProgress(bookId:bookTitle:sectionIndex:sectionTitle:elapsedSeconds:totalSectionSeconds:updatedAt:)` — upserts `PlaybackProgressRecord` by `bookId` and saves context.
    * `progress(for bookId: String) -> PlaybackProgressRecord?`
    * `mostRecentProgress() -> PlaybackProgressRecord?` — sorted by `SortDescriptor(\PlaybackProgressRecord.updatedAt, order: .reverse)` with `fetchLimit = 1`.
    * `clearProgress(for bookId: String)`
  * **Bookmarks:**
    * `toggleBookmark(for book: Book)` and `isBookmarked(bookId: String) -> Bool`
  * **Offline Chapters:**
    * `recordDownloadedChapter(bookId:bookTitle:sectionIndex:relativeFilePath:fileBytes:)` — upserts `DownloadedChapterRecord` by `chapterKey`.
    * `downloadedChapter(bookId: String, sectionIndex: Int) -> DownloadedChapterRecord?`
    * `downloadedChapters(for bookId: String) -> [DownloadedChapterRecord]`
    * `removeDownloadedChapters(for bookId: String)`

### 8.3 `FileDownloadClientProtocol` & `AudioPlayerProtocol`
* `FileDownloadClientProtocol`:
  ```swift
  public protocol FileDownloadClientProtocol: Sendable {
      func downloadFile(from remoteURL: URL) async throws -> URL
  }
  ```
  Implemented by `URLSessionFileDownloadClient` (using `URLSession.shared.download(from:)`) and a deterministic stub/mock client for tests.
* `AudioPlayerProtocol`: Abstracts `AVPlayer` operations (`load(url:startAt:)`, `play()`, `pause()`, `seek(to:)`, `setRate(_:)`, periodic time callback, and item-did-end callback) so playback, offline file fallback, and resume logic can be unit-tested deterministically without network audio.

---

## 9. Universal Layout Matrix (iPhone, iPhone Duo & iPad)

### 9.1 `RootSplitView` Structure
Use a two-column `NavigationSplitView` as the root navigation container:

```swift
struct RootSplitView: View {
    @State private var selectedBook: Book?
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            BookSidebarView(selectedBook: $selectedBook)
                .navigationSplitViewColumnWidth(min: 280, ideal: 330, max: 420)
        } detail: {
            if let selectedBook {
                BookDetailView(book: selectedBook)
                    .id(selectedBook.id)
            } else {
                EmptyDetailPlaceholderView()
            }
        }
        .navigationSplitViewStyle(.balanced)
        .safeAreaInset(edge: .bottom) {
            MiniPlayerView()
        }
    }
}
```

### 9.2 Cross-Device & Pose Behavior Matrix

| Aspect | iPhone & iPhone Duo Outer Display (`compact` width) | iPhone Duo Inner Display (`regular` width, open & folded) | iPad (`regular` width, Full Screen, Split View & Stage Manager) |
| :--- | :--- | :--- | :--- |
| **Navigation Flow** | Collapses to single-column stack (`BookSidebarView` $\rightarrow$ `BookDetailView`), preserving `selectedBook` when unfolded. | Expands to two-column split view (`Sidebar` + `Detail`); system automatically adjusts column widths/margins around the center fold. | Expands to two-column split view (`Sidebar` + `Detail`) across full screen and multitasking window widths. |
| **Toolbar & Bar Axis** | On iPhone Duo outer display, system places navigation/toolbar controls vertically on the side edge to maximize vertical space; items use `Label(title, systemImage:)` so icons render cleanly. | Sidebar shows horizontal bars; detail view adapts toolbar placement automatically for vertical/horizontal edges. | Standard top/leading/trailing navigation bar placements with pointer hover effects. |
| **Empty Detail State** | Not shown (starts on search/library list). | Displays `EmptyDetailPlaceholderView` (`ContentUnavailableView`) in the trailing pane until a book is selected. | Displays `EmptyDetailPlaceholderView` (`ContentUnavailableView`) in the trailing pane until a book is selected. |
| **Mini-Player Layout** | Full-width docked bar in `.safeAreaInset(edge: .bottom)`, automatically respecting camera & vertical bar safe areas. | Inset bottom bar that avoids the active center folding region (`ReservedRegion`) so play/pause controls remain easy to tap. | Centered floating pill (`maxWidth: 640`) inset at the bottom with inline `+/- 15s` skip buttons when space permits. |
| **Now Playing Sheet** | Standard `.sheet` presentation. | Uses `ArrangementView` (`.split`) inside `NowPlayingView` so book artwork/metadata sits on one side of the fold and transport controls sit on the other when partially folded. | Centered `.sheet` with `Space` (play/pause) and `Cmd + [` / `Cmd + ]` (skip 15s) keyboard shortcuts. |

---

## 10. Offline Download & Resume-Position Lifecycle Specifications

### 10.1 Offline Download & Local Playback Flow
1. **Download Initiation:** User taps **Download Audiobook** on `BookDetailView` (`accessibilityIdentifier("download_book_button")`). `OfflineDownloadService` iterates through the book's `ChapterSection` items that have a valid stream URL and are not already downloaded.
2. **Progress & Resilience:** Each chapter saves to `<storageRoot>/OfflineAudiobooks/<bookId>/chapter_<index>.mp3`, records a `DownloadedChapterRecord` in SwiftData, and updates observable book download progress (`0.0...1.0`, `downloaded`, or `failed(reason)`). If a chapter fails, `OfflineDownloadService` records a plain-language failure state and lets the user retry.
3. **Local-First Playback:** When `AudiobookPlayerService` plays or resumes `sectionIndex`, it checks `libraryStore.downloadedChapter(bookId: detail.id, sectionIndex: sectionIndex)`. If the file exists on disk at the resolved local URL, it loads that local file URL directly—enabling full offline listening without network access.
4. **Removal / Storage Cleanup:** Tapping **Remove Download** (`accessibilityIdentifier("remove_download_button")`) deletes the `<bookId>` directory from disk and deletes all matching `DownloadedChapterRecord` rows from SwiftData.

### 10.2 Resume-Position Checkpoint Lifecycle
1. **Periodic Checkpoint:** Attach a `5.0`-second periodic time observer during active playback to upsert `(bookId, bookTitle, sectionIndex, sectionTitle, elapsedSeconds, totalSectionSeconds, updatedAt)` into SwiftData via `LibraryStore`.
2. **Immediate Event Flushes:** Persist progress immediately upon:
   * User tapping **Pause** or receiving an `AVAudioSession` interruption/route-change pause.
   * User scrubbing or tapping `+/- 15s` skip buttons.
   * User manually selecting a different chapter.
   * App transitioning to `.inactive` or `.background` via `@Environment(\.scenePhase)` in `VoxShelfApp`.
3. **Seek-on-Resume:**
   * Calling `playerService.resume(book: detail)` looks up `libraryStore.progress(for: detail.id)`.
   * Resolves the local offline MP3 URL if downloaded (or remote stream URL otherwise) for `progress.sectionIndex` and seeks to `CMTime(seconds: progress.elapsedSeconds, preferredTimescale: 600)` once ready.
   * Applies an optional `3.0`-second smart rewind buffer (clamped to `>= 0`) when resuming a session paused for more than 5 minutes.
4. **Automatic Chapter Advancement:**
   * On `AVPlayerItemDidPlayToEndTime`, if `sectionIndex + 1 < sections.count`, automatically load the next chapter (preferring local offline file if available) at `elapsedSeconds = 0` and immediately upsert the updated `PlaybackProgressRecord` in SwiftData.

---

## 11. UI Screens, Accessibility & Test Identifiers

Every screen must adhere to the **Native, Accessibility Focused, Natural, Minimal** design philosophy—using semantic typography, Dynamic Type-safe layouts (no fixed text heights), minimum `44x44` pt hit targets, VoiceOver labels/values, and deterministic `.accessibilityIdentifier(...)` modifiers for `XCUITest`:

| Screen / Component | Design, VoiceOver & Accessibility Identifiers |
| :--- | :--- |
| **`RootSplitView` / `EmptyDetailPlaceholderView`** | • **Empty Placeholder** (`"empty_detail_placeholder"`): Displayed on regular-width iPhone Duo & iPad layouts before a book is selected, with clear VoiceOver guidance (`"Choose an audiobook from the sidebar to view chapters and listen"`). |
| **`BookSidebarView`** | • **Continue Listening Card** (`"continue_listening_card"`): Shown when `libraryStore.mostRecentProgress() != nil`, displaying book title, chapter name, formatted time, offline availability badge if downloaded, accessible progress bar, and **Resume** button (`"resume_playback_button"` with VoiceOver label `"Resume \(bookTitle), \(sectionTitle)"`).<br>• **Search Input** (`"search_text_field"`) & **Search Button** (`"search_submit_button"`).<br>• **Book Row** (`"book_row_\(book.id)"`): Combined accessibility element reading title, authors, total duration, and offline status cleanly at all Dynamic Type sizes, with `.hoverEffect(.highlight)`. |
| **`BookDetailView`** | • **Primary Playback CTA** (`"detail_primary_play_button"`): Reads `"Resume Chapter \(index + 1) • \(formattedTime)"` if progress exists, or `"Start Listening"` otherwise.<br>• **Download / Offline Action** (`"download_book_button"` / `"remove_download_button"`): Shows download progress (`"Downloading 65%"`), `"Downloaded for Offline"` status, or `"Remove Download"` action, with `Label(title, systemImage:)` so toolbar/action buttons adapt cleanly.<br>• **Bookmark Toolbar Item** (`"bookmark_toggle_button"`): Uses `Label("Save", systemImage: ...)` with `.visibilityPriority(...)` so iPhone Duo vertical bars and overflow menus render icon + title properly, with descriptive `"Save to Library"` / `"Remove from Library"` VoiceOver label.<br>• **Chapter Rows** (`"chapter_row_\(index)"`): Chapter number, title, playtime, offline availability indicator, and completion/progress status. |
| **`MiniPlayerView`** | • **Container** (`"mini_player_bar"`): Safe-area inset player bar displaying active book/chapter title, offline/streaming indicator, `44x44` pt play/pause button (`"mini_player_play_pause"`), optional inline `+/- 15s` skip buttons on regular width, and tap/VoiceOver action to expand `NowPlayingView` while keeping controls clear of reserved folding regions. |
| **`NowPlayingView`** | • Uses `ArrangementView` (`.split`) to separate book summary/progress from playback controls across iPhone Duo poses without placing `ArrangementView` inside a `ScrollView` or `List`.<br>• **Scrubber Slider** (`"now_playing_scrubber"` with formatted elapsed/remaining VoiceOver values), **Rewind 15s** (`"skip_backward_button"`), **Play/Pause** (`"now_playing_play_pause"`), **Forward 15s** (`"skip_forward_button"`), **Speed Selector** (`"playback_speed_button"`). Includes hardware keyboard shortcuts and respects `@Environment(\.accessibilityReduceMotion)`. |

---

## 12. Step-by-Step Build Plan for an Agentic AI

Execute these milestones sequentially. Do not proceed to the next milestone until the current milestone compiles with **zero Swift 6 warnings/errors** and passes all applicable tests.

### Milestone 1: Universal Project Setup & Swift 6 Concurrency Baseline
1. Initialize the Xcode universal iOS, iPhone Duo & iPadOS App project (`VoxShelf`, `TARGETED_DEVICE_FAMILY = "1,2"`) built with the latest Xcode SDK and Swift 6 language mode enabled.
2. Add two test targets:
   * `VoxShelfTests` (using Apple's **Swift Testing** framework).
   * `VoxShelfUITests` (using **XCUITest**).
3. Configure `Info.plist` / Capabilities for **Audio, AirPlay, and Picture in Picture** (`UIBackgroundModes: ["audio"]`) and support all portrait and landscape orientations so iPhone Duo poses and iPad rotations work seamlessly.
4. Add `LibriVoxModels.swift` (from Section 7.3) and download state types in `Sources/Core/Models/` with `Sendable` and `Hashable` conformance.

### Milestone 2: Decoupled `LibriVoxAPI` & Injectable Transport
1. Add `LibriVoxAPIError.swift` (Section 7.1), `HTTPClientProtocol.swift` (Section 7.2), and `LibriVoxAPI.swift` (Section 7.4) in `Sources/Core/Networking/`.
2. Add a launch-argument stub mode (`-UITestingStubMode`) that swaps the live `HTTPClientProtocol` and `FileDownloadClientProtocol` for deterministic in-memory/local stub clients when running UI tests.

### Milestone 3: SwiftData Persistence Layer (`PlaybackProgressRecord`, `SavedBookRecord`, `DownloadedChapterRecord`, `LibraryStore`)
1. Define `@Model final class PlaybackProgressRecord`, `@Model final class SavedBookRecord`, and `@Model final class DownloadedChapterRecord` in `Sources/Core/Persistence/`.
2. Implement `@MainActor @Observable final class LibraryStore` accepting a `ModelContainer` (supporting both persistent disk storage and `ModelConfiguration(isStoredInMemoryOnly: true)` for tests).
3. Implement CRUD operations using `FetchDescriptor` and `#Predicate`:
   * Bookmark toggling & lookup (`toggleBookmark(_:)`, `isBookmarked(bookId:)`).
   * Progress upsert, lookup, most-recent query, and deletion (`saveProgress(...)`, `progress(for:)`, `mostRecentProgress()`, `clearProgress(for:)`).
   * Offline chapter recording, lookup, listing, and deletion (`recordDownloadedChapter(...)`, `downloadedChapter(bookId:sectionIndex:)`, `downloadedChapters(for:)`, `removeDownloadedChapters(for:)`).

### Milestone 4: Offline Download Service (`OfflineDownloadService`) & `AudiobookPlayerService`
1. Implement `FileDownloadClientProtocol`, `URLSessionFileDownloadClient`, and `@MainActor @Observable final class OfflineDownloadService` with an injectable storage directory URL, progress reporting, cancellation, and SwiftData + filesystem cleanup on delete.
2. Define `AudioPlayerProtocol` and implement `AVAudioPlayerAdapter` wrapping `AVPlayer`, `AVAudioSession` (`.playback` category, interruption & route-change observers), `MPNowPlayingInfoCenter`, and `MPRemoteCommandCenter`.
3. Implement `@MainActor @Observable final class AudiobookPlayerService` wired to `LibraryStore` and `OfflineDownloadService`:
   * Automatically resolve local offline file URLs when a chapter is downloaded before falling back to remote streaming URLs.
   * Implement `play(book:sectionIndex:startAt:)`, `resume(book:)`, `togglePlayPause()`, `seek(to:)`, `skip(by:)`, `setRate(_:)`, and `flushProgress()`.
   * Wire the 5-second periodic observer and chapter-completion auto-advance.

### Milestone 5: Universal iPhone, iPhone Duo & iPad SwiftUI Views
1. Implement `RootSplitView` using `NavigationSplitView(columnVisibility:)` with `.navigationSplitViewStyle(.balanced)`, binding `selectedBook` between `BookSidebarView` and `BookDetailView` / `EmptyDetailPlaceholderView`.
2. Implement `SearchViewModel` + `BookSidebarView` (including the **Continue Listening** card, offline badges, semantic Dynamic Type layouts, pointer hover effects, and plain-language empty/error states).
3. Implement `BookDetailViewModel` + `BookDetailView` with size-class adaptive header layout, download/remove-download controls and progress indicator, `Label(title, systemImage:)` toolbar actions with `.visibilityPriority(...)` for vertical bars on iPhone Duo, dynamic **Resume Chapter** CTA, and per-chapter offline/completion indicators.
4. Implement `MiniPlayerView` (safe-area inset and `ReservedRegion`-aware so controls stay clear of camera occlusions and the center hinge) and `NowPlayingView` (using `ArrangementView` to separate book info from playback controls across iPhone Duo poses, `44x44` pt controls, keyboard shortcuts, VoiceOver labels/values, and `accessibilityReduceMotion` awareness).
5. Attach `.modelContainer(libraryStore.modelContainer)` in `VoxShelfApp` and observe `@Environment(\.scenePhase)` so moving to `.inactive` or `.background` calls `playerService.flushProgress()`.

### Milestone 6: Unit & Integration Tests (`VoxShelfTests` via Swift Testing)
Write tests in `VoxShelfTests` using `import Testing`, `@Test`, `#expect`, and `#require`:
1. **API & Parsing Tests:**
   * Parameterized `@Test` verifying decoding of both JSON Array and JSON Dictionary `books` responses.
   * Verify `String` and `Int` ID parsing.
   * Verify HTTP non-200 status errors (`LibriVoxAPIError.httpStatus`) and malformed JSON (`LibriVoxAPIError.decodingError`).
2. **SearchViewModel Tests:**
   * Verify loading state transitions, populated book results, empty query handling, and error message display using a mocked `HTTPClientProtocol`.
3. **SwiftData Persistence Tests (`LibraryStoreSwiftDataTests`):**
   * Create an isolated in-memory `ModelContainer` (`Schema([PlaybackProgressRecord.self, SavedBookRecord.self, DownloadedChapterRecord.self])`, `ModelConfiguration(isStoredInMemoryOnly: true)`) per test.
   * Verify saving and updating (`@Attribute(.unique)` upsert) `PlaybackProgressRecord` for multiple books, confirming `sectionIndex` and `elapsedSeconds` persist accurately.
   * Verify `mostRecentProgress()` returns the book with the latest `updatedAt` date.
   * Verify `clearProgress(for:)` deletes only the targeted book's record, `toggleBookmark` persists `SavedBookRecord`, and `DownloadedChapterRecord` CRUD operations work accurately.
4. **Offline Download & Local Playback Tests (`OfflineDownloadTests`):**
   * Using an isolated temporary directory and mock `FileDownloadClientProtocol` + `AudioPlayerProtocol`, verify `downloadBook(_:)` writes chapter files to disk, records `DownloadedChapterRecord` in SwiftData, and updates download state.
   * Verify `AudiobookPlayerService` loads the local offline file URL rather than the remote stream URL when a chapter is downloaded.
   * Verify `deleteDownload(bookId:)` removes the files from disk and clears the SwiftData records.
5. **Playback Resume Tests (`PlaybackResumeTests`):**
   * Using a mock `AudioPlayerProtocol` and an in-memory SwiftData `LibraryStore`, verify `resume(book:)` loads the saved `sectionIndex` and seeks to `elapsedSeconds`.
   * Verify pausing, seeking, or completing a chapter updates SwiftData via `LibraryStore`.

### Milestone 7: End-to-End UI Tests (`VoxShelfUITests` on iPhone, iPhone Duo & iPad)
Write UI tests in `AudiobookFlowUITests.swift` launching `XCUIApplication` with `-UITestingStubMode` (handling compact outer/phone navigation and regular inner/iPad split-column layouts):
1. **`testSearchAndPlayFlow`:**
   * On regular width (unfolded iPhone Duo / iPad), verify `"empty_detail_placeholder"` is initially visible.
   * Enter `"Dickens"` into `"search_text_field"`, tap `"search_submit_button"`, verify result row appears, tap it to show `BookDetailView`, tap Chapter 1, and assert `"mini_player_bar"` becomes visible.
2. **`testDownloadAudiobookForOfflineListening`:**
   * Open a book in `BookDetailView`, tap `"download_book_button"`, verify offline downloaded status appears, and verify `"remove_download_button"` is available.
3. **`testResumePositionAcrossAppRelaunch`:**
   * Start playback on a book, advance/pause playback so progress is saved in SwiftData, terminate the app (`app.terminate()`), relaunch (`app.launch()`), verify `"continue_listening_card"` is visible, tap `"resume_playback_button"`, and verify playback resumes on the saved chapter.

### Milestone 8: Final Universal Build & Verification Gate
1. Run the complete test suite across **iPhone**, **iPhone Duo** (via Xcode Device Hub / Simulator poses), and **iPad** destinations:
   ```bash
   xcodebuild test \
     -project VoxShelf.xcodeproj \
     -scheme VoxShelf \
     -destination 'platform=iOS Simulator,name=iPhone 16'

   xcodebuild test \
     -project VoxShelf.xcodeproj \
     -scheme VoxShelf \
     -destination 'platform=iOS Simulator,name=iPhone Duo'

   xcodebuild test \
     -project VoxShelf.xcodeproj \
     -scheme VoxShelf \
     -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M4)'
   ```
2. Preview and verify closed, partially folded, and fully open iPhone Duo poses in Xcode Device Hub, confirming **0 compiler warnings**, **0 Swift 6 concurrency errors**, and **100% passing unit and UI tests**.