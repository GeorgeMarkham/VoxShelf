import Foundation

nonisolated public protocol FileDownloadClientProtocol: Sendable {
    func downloadFile(from remoteURL: URL) async throws -> URL
}

nonisolated public struct URLSessionFileDownloadClient: FileDownloadClientProtocol {
    public init() {}

    @concurrent
    public func downloadFile(from remoteURL: URL) async throws -> URL {
        let (tempURL, response) = try await URLSession.shared.download(from: remoteURL)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            try? FileManager.default.removeItem(at: tempURL)
            throw URLError(.badServerResponse)
        }
        let stable = FileManager.default.temporaryDirectory
            .appendingPathComponent("vox_\(UUID().uuidString).mp3")
        try FileManager.default.moveItem(at: tempURL, to: stable)
        return stable
    }
}
