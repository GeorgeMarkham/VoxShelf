import Foundation

/// Decodes an optional URL string, trimming whitespace and upgrading http to https.
nonisolated func decodeLink<Key: CodingKey>(_ container: KeyedDecodingContainer<Key>, _ key: Key) -> URL? {
    let raw: String? = try? container.decodeIfPresent(String.self, forKey: key)
    guard var text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { return nil }
    if text.hasPrefix("http://") { text = "https://" + text.dropFirst(7) }
    return URL(string: text)
}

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
    public let thumbnailURL: URL?
    public let coverURL: URL?

    public var authorSummary: String {
        authors.isEmpty ? "Unknown Author" : authors.map(\.fullName).joined(separator: ", ")
    }

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case authors
        case totalTime = "totaltime"
        case language
        case thumbnailURL = "coverart_thumbnail"
        case coverURL = "coverart_jpg"
    }

    public init(
        id: String,
        title: String,
        authors: [Author] = [],
        totalTime: String? = nil,
        language: String? = nil,
        thumbnailURL: URL? = nil,
        coverURL: URL? = nil
    ) {
        self.id = id
        self.title = title
        self.authors = authors
        self.totalTime = totalTime
        self.language = language
        self.thumbnailURL = thumbnailURL
        self.coverURL = coverURL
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
        self.thumbnailURL = decodeLink(container, .thumbnailURL)
        self.coverURL = decodeLink(container, .coverURL)
    }
}

public struct ChapterSection: Codable, Sendable, Identifiable, Equatable, Hashable {
    public let id: String
    public let sectionNumber: Int
    public let title: String
    public let playtimeSeconds: Int?
    public let streamURL: URL?
    /// Where this chapter starts inside its audio file; nil when the file is the chapter.
    public let fileOffsetSeconds: Double?

    enum CodingKeys: String, CodingKey {
        case id
        case sectionNumber = "section_number"
        case title
        case playtime
        case listenUrl = "listen_url"
        case filePath = "file_path"
        case fileOffset = "file_offset"
    }

    public init(
        id: String,
        sectionNumber: Int,
        title: String,
        playtimeSeconds: Int? = nil,
        streamURL: URL? = nil,
        fileOffsetSeconds: Double? = nil
    ) {
        self.id = id
        self.sectionNumber = sectionNumber
        self.title = title
        self.playtimeSeconds = playtimeSeconds
        self.streamURL = streamURL
        self.fileOffsetSeconds = fileOffsetSeconds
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
        self.fileOffsetSeconds = try? container.decodeIfPresent(Double.self, forKey: .fileOffset)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(sectionNumber, forKey: .sectionNumber)
        try container.encode(title, forKey: .title)
        try container.encodeIfPresent(playtimeSeconds, forKey: .playtime)
        try container.encodeIfPresent(streamURL?.absoluteString, forKey: .listenUrl)
        try container.encodeIfPresent(fileOffsetSeconds, forKey: .fileOffset)
    }
}

public struct BookDetail: Codable, Sendable, Identifiable, Equatable, Hashable {
    public let id: String
    public let title: String
    public let description: String?
    public let authors: [Author]
    public let totalTime: String?
    public let sections: [ChapterSection]
    public let thumbnailURL: URL?
    public let coverURL: URL?

    enum CodingKeys: String, CodingKey {
        case id
        case title
        case description
        case authors
        case totalTime = "totaltime"
        case sections
        case thumbnailURL = "coverart_thumbnail"
        case coverURL = "coverart_jpg"
    }

    public init(
        id: String,
        title: String,
        description: String? = nil,
        authors: [Author] = [],
        totalTime: String? = nil,
        sections: [ChapterSection] = [],
        thumbnailURL: URL? = nil,
        coverURL: URL? = nil
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.authors = authors
        self.totalTime = totalTime
        self.sections = sections
        self.thumbnailURL = thumbnailURL
        self.coverURL = coverURL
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
        self.thumbnailURL = decodeLink(container, .thumbnailURL)
        self.coverURL = decodeLink(container, .coverURL)

        let rawSections = try container.decodeIfPresent([ChapterSection].self, forKey: .sections) ?? []
        self.sections = rawSections.enumerated().map { index, section in
            ChapterSection(
                id: section.id,
                sectionNumber: index + 1,
                title: section.title,
                playtimeSeconds: section.playtimeSeconds,
                streamURL: section.streamURL,
                fileOffsetSeconds: section.fileOffsetSeconds
            )
        }
    }

    public var authorSummary: String {
        authors.isEmpty ? "Unknown Author" : authors.map(\.fullName).joined(separator: ", ")
    }
}
