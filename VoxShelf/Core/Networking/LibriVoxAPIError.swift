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
