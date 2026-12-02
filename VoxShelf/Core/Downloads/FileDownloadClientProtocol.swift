import Foundation

nonisolated public protocol FileDownloadClientProtocol: Sendable {
    func downloadFile(from remoteURL: URL) async throws -> URL
}

nonisolated public struct URLSessionFileDownloadClient: FileDownloadClientProtocol {
    public init() {}

    public func downloadFile(from remoteURL: URL) async throws -> URL {
        let (tempURL, _) = try await URLSession.shared.download(from: remoteURL)
        let stable = FileManager.default.temporaryDirectory
            .appendingPathComponent("vox_\(UUID().uuidString).mp3")
        try FileManager.default.moveItem(at: tempURL, to: stable)
        return stable
    }
}
