import Foundation

enum PlaybackSettings {
    static let readAheadKey = "playback.readAheadSeconds"
    static let defaultReadAhead = 30
    /// Seconds of audio to buffer ahead while streaming. 0 lets the system decide.
    static let readAheadOptions: [Int] = [0, 10, 30, 60, 120]

    static var readAheadSeconds: Double {
        let stored: Int = (UserDefaults.standard.object(forKey: readAheadKey) as? Int) ?? defaultReadAhead
        return Double(max(stored, 0))
    }

    static func label(for seconds: Int) -> String {
        seconds == 0 ? "Automatic" : "\(seconds) seconds"
    }
}
