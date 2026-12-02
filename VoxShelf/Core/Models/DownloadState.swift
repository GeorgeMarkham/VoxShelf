import Foundation

public enum DownloadState: Sendable, Equatable {
    case notDownloaded
    case downloading(progress: Double)
    case downloaded(chapterCount: Int, totalBytes: Int64)
    case failed(reason: String)
}
