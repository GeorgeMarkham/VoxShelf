import Foundation
import AVFoundation
import MediaPlayer

@MainActor
final class AVAudioPlayerAdapter: AudioPlayerProtocol {
    var onTimeUpdate: ((Double, Double?) -> Void)?
    var onItemEnded: (() -> Void)?
    var onExternalPause: (() -> Void)?
    var onExternalPlay: (() -> Void)?
    var onFailure: (() -> Void)?

    private var statusObservation: NSKeyValueObservation?
    private var failObserver: NSObjectProtocol?
    private var stallObserver: NSObjectProtocol?
    private let player = AVPlayer()
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var observers: [NSObjectProtocol] = []
    private var rate: Float = 1.0
    private var isSessionActive = false
    private var isActivatingSession = false
    private var wantsPlay = false
    private var shouldResumeAfterInterruption = false
    private var loadGeneration = 0
    private var pendingSeeks = 0
    private let seekTolerance = CMTime(seconds: 1, preferredTimescale: 600)

    init() {
        player.defaultRate = 1.0
        player.audiovisualBackgroundPlaybackPolicy = .continuesIfPossible

        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.pendingSeeks == 0,
                      let item = self.player.currentItem, item.status == .readyToPlay else { return }
                // Read the live position so a tick queued for a previous item can't overwrite the new one.
                let seconds = self.player.currentTime().seconds
                let value = item.duration.seconds
                let duration: Double? = (value.isFinite && value > 0) ? value : nil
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
                if let raw {
                    switch AVAudioSession.InterruptionType(rawValue: raw) {
                    case .began:
                        self?.shouldResumeAfterInterruption = self?.wantsPlay ?? false
                        self?.isSessionActive = false
                        self?.wantsPlay = false
                        self?.onExternalPause?()
                    case .ended:
                        let optionsRaw = note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
                        let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw)
                        if options.contains(.shouldResume), self?.shouldResumeAfterInterruption == true {
                            self?.shouldResumeAfterInterruption = false
                            self?.onExternalPlay?()
                        }
                    @unknown default:
                        break
                    }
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
        let defaultsChange = center.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.applyReadAhead()
            }
        }
        observers = [interruption, route, defaultsChange]
    }

    /// Applies the read-ahead setting to the live item without reloading, so playback and position are untouched.
    private func applyReadAhead() {
        guard let item = player.currentItem else { return }
        let value: Double = PlaybackSettings.readAheadSeconds
        if item.preferredForwardBufferDuration != value {
            item.preferredForwardBufferDuration = value
        }
    }

    func load(url: URL, startAt seconds: Double) {
        loadGeneration += 1
        pendingSeeks = 0
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        let item = AVPlayerItem(url: url)
        // A larger read-ahead buffer smooths over network jitter when streaming.
        item.preferredForwardBufferDuration = PlaybackSettings.readAheadSeconds
        if let stallObserver {
            NotificationCenter.default.removeObserver(stallObserver)
        }
        stallObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemPlaybackStalled,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.player.currentItem === item, self.wantsPlay else { return }
                // Nudge playback so a drained buffer recovers instead of leaving the stream stuck.
                self.player.play()
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.player.currentItem === item else { return }
                self.onItemEnded?()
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
                guard let self, self.player.currentItem === item else { return }
                self.onFailure?()
            }
        }
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] observed, _ in
            if observed.status == .failed {
                Task { @MainActor in
                    guard let self, self.player.currentItem === observed else { return }
                    self.onFailure?()
                }
            }
        }
        player.replaceCurrentItem(with: item)
        if seconds.isFinite, seconds > 0 {
            beginSeek(to: CMTime(seconds: seconds, preferredTimescale: 600))
        }
    }

    /// Seeks and suppresses time updates until the seek lands, so a tick can't report the pre-seek position.
    private func beginSeek(to time: CMTime) {
        pendingSeeks += 1
        let generation = loadGeneration
        player.seek(to: time, toleranceBefore: seekTolerance, toleranceAfter: seekTolerance) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.loadGeneration == generation else { return }
                self.pendingSeeks = max(self.pendingSeeks - 1, 0)
            }
        }
    }

    func play() {
        shouldResumeAfterInterruption = false
        wantsPlay = true
        if isSessionActive {
            startPlayback()
            return
        }
        guard !isActivatingSession else { return }
        isActivatingSession = true
        Task { @MainActor [weak self] in
            let session = AVAudioSession.sharedInstance()
            do {
                try session.setCategory(.playback, mode: .spokenAudio)
                try await session.activate()
                self?.sessionActivationFinished(success: true)
            } catch {
                self?.sessionActivationFinished(success: false)
            }
        }
    }

    private func sessionActivationFinished(success: Bool) {
        isActivatingSession = false
        isSessionActive = success
        guard success else {
            wantsPlay = false
            onFailure?()
            return
        }
        if wantsPlay { startPlayback() }
    }

    private func startPlayback() {
        // play() honours defaultRate and keeps stall-avoidance buffering; setting `rate` directly would bypass it.
        player.defaultRate = rate
        player.play()
        MPNowPlayingInfoCenter.default().playbackState = .playing
        MPNowPlayingInfoCenter.default()
    }

    func pause() {
        wantsPlay = false
        player.pause()
        MPNowPlayingInfoCenter.default().playbackState = .paused
    }

    func seek(to seconds: Double) {
        guard seconds.isFinite else { return }
        beginSeek(to: CMTime(seconds: max(seconds, 0), preferredTimescale: 600))
    }

    func setRate(_ rate: Float) {
        self.rate = rate
        player.defaultRate = rate
        if wantsPlay, player.timeControlStatus != .paused {
            player.play()
        }
    }
}
