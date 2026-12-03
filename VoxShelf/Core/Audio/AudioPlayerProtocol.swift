import Foundation

@MainActor
protocol AudioPlayerProtocol: AnyObject {
    /// Called with (elapsedSeconds, durationSeconds or nil) on a regular interval.
    var onTimeUpdate: ((Double, Double?) -> Void)? { get set }
    var onItemEnded: (() -> Void)? { get set }
    /// Called when the system pauses playback (interruption, route change, remote pause).
    var onExternalPause: (() -> Void)? { get set }
    var onExternalPlay: (() -> Void)? { get set }
    /// Called when the current item cannot be loaded or played.
    var onFailure: (() -> Void)? { get set }

    func load(url: URL, startAt seconds: Double)
    func play()
    func pause()
    func seek(to seconds: Double)
    func setRate(_ rate: Float)
}
