import Foundation
import AVFoundation

@MainActor
final class AVAudioPlayerAdapter: AudioPlayerProtocol {
    var onTimeUpdate: ((Double, Double?) -> Void)?
    var onItemEnded: (() -> Void)?
    var onExternalPause: (() -> Void)?
    var onExternalPlay: (() -> Void)?
    var onFailure: (() -> Void)?

    private var statusObservation: NSKeyValueObservation?
    private var failObserver: NSObjectProtocol?
    private let player = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var observers: [NSObjectProtocol] = []
    private var rate: Float = 1.0
    private var isSessionActive = false
    private var isActivatingSession = false
    private var wantsPlay = false

    init() {
        player.defaultRate = 1.0

        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            let seconds = time.seconds
            Task { @MainActor in
                guard let self else { return }
                var duration: Double?
                if let item = self.player.currentItem {
                    let value = item.duration.seconds
                    if value.isFinite && value > 0 { duration = value }
                }
                if seconds.isFinite {
                    self.onTimeUpdate?(seconds, duration)
                }
            }
        }

        let center = NotificationCenter.default
        let interruption = center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            Task { @MainActor in
                if let raw, AVAudioSession.InterruptionType(rawValue: raw) == .began {
                    self?.isSessionActive = false
                    self?.wantsPlay = false
                    self?.onExternalPause?()
                }
            }
        }
        let route = center.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            Task { @MainActor in
                if let raw, AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable {
                    self?.onExternalPause?()
                }
            }
        }
        observers = [interruption, route]
    }

    func load(url: URL, startAt seconds: Double) {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        let item = AVPlayerItem(url: url)
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.onItemEnded?()
            }
        }
        if let failObserver {
            NotificationCenter.default.removeObserver(failObserver)
        }
        failObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.onFailure?()
            }
        }
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] observed, _ in
            if observed.status == .failed {
                Task { @MainActor in
                    self?.onFailure?()
                }
            }
        }
        player.replaceCurrentItem(with: item)
        if seconds.isFinite, seconds > 0 {
            player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
        }
    }

    func play() {
        wantsPlay = true
        if isSessionActive {
            startPlayback()
            return
        }
        guard !isActivatingSession else { return }
        isActivatingSession = true
        Task { [weak self] in
            let session = AVAudioSession.sharedInstance()
            var succeeded = false
            do {
                try session.setCategory(.playback, mode: .spokenAudio)
                succeeded = try await session.activate()
            } catch {
                succeeded = false
            }
            self?.sessionActivationFinished(success: succeeded)
        }
    }

    private func sessionActivationFinished(success: Bool) {
        isActivatingSession = false
        isSessionActive = success
        if wantsPlay { startPlayback() }
    }

    private func startPlayback() {
        player.defaultRate = rate
        player.play()
        player.rate = rate
    }

    func pause() {
        wantsPlay = false
        player.pause()
    }

    func seek(to seconds: Double) {
        guard seconds.isFinite else { return }
        player.seek(
            to: CMTime(seconds: max(seconds, 0), preferredTimescale: 600),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        )
    }

    func setRate(_ rate: Float) {
        self.rate = rate
        player.defaultRate = rate
        if player.timeControlStatus != .paused {
            player.rate = rate
        }
    }
}
