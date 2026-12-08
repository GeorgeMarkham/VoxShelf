import AVFoundation
import MediaPlayer

@MainActor
final class AudioStreamPlayer: AudioPlayerProtocol {
    // MARK: - AudioPlayerProtocol Callbacks

    var onTimeUpdate: ((Double, Double?) -> Void)?
    var onItemEnded: (() -> Void)?
    var onExternalPause: (() -> Void)?
    var onExternalPlay: (() -> Void)?
    var onFailure: (() -> Void)?

    // MARK: - Private State

    private let player = AVPlayer()
    private var loadTask: Task<Void, Never>?
    private var observationTask: Task<Void, Never>?
    private var timeObserverToken: Any?
    private var sessionTasks: [Task<Void, Never>] = []

    private var currentElapsed: Double = 0
    private var currentDuration: Double?
    private var pendingStartTime: Double = 0
    private var isItemReady = false
    private var wantsPlay = false
    private var isSessionActive = false
    private var isActivatingSession = false
    private var rate: Float = 1.0

    init() {
        configureAudioSession()
        configureRemoteCommands()
        observeSession()
        player.automaticallyWaitsToMinimizeStalling = true
    }

    deinit {
        if let token = timeObserverToken {
            player.removeTimeObserver(token)
        }
        loadTask?.cancel()
        observationTask?.cancel()
        sessionTasks.forEach { $0.cancel() }
    }

    // MARK: - AudioPlayerProtocol

    func load(url: URL, startAt seconds: Double) {
        cleanupCurrentItem()
        isItemReady = false
        wantsPlay = false
        currentElapsed = max(0, seconds)
        currentDuration = nil
        pendingStartTime = max(0, seconds)

        // Swap the item synchronously (AVPlayer loads and buffers it itself) so the
        // player never sits item-less between chapters while backgrounded.
        let item = AVPlayerItem(url: url)
        item.preferredForwardBufferDuration = 30
        player.replaceCurrentItem(with: item)
        startObserving(item: item)
        isItemReady = true

        let start = pendingStartTime
        if start > 0 {
            loadTask = Task { [weak self] in
                guard let self else { return }
                let target = CMTime(seconds: start, preferredTimescale: 600)
                await self.player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
            }
        }
        onTimeUpdate?(currentElapsed, currentDuration)
    }

    func play() {
        wantsPlay = true
        guard isItemReady else { return }
        startPlayback()
    }

    func pause() {
        wantsPlay = false
        player.pause()
        updateNowPlayingInfo()
    }

    func seek(to seconds: Double) {
        let clamped = max(0, min(seconds, currentDuration ?? seconds))
        currentElapsed = clamped
        pendingStartTime = clamped
        guard isItemReady else { return }

        Task { [weak self] in
            guard let self else { return }
            let target = CMTime(seconds: clamped, preferredTimescale: 600)
            await self.player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero)
            self.updateNowPlayingInfo()
            self.onTimeUpdate?(self.currentElapsed, self.currentDuration)
        }
    }

    func setRate(_ rate: Float) {
        self.rate = rate
        player.defaultRate = rate
        if player.rate > 0 {
            player.rate = rate
        }
    }

    private func startPlayback() {
        guard !isSessionActive else {
            player.defaultRate = rate
            player.play()
            updateNowPlayingInfo()
            return
        }
        guard !isActivatingSession else { return }
        isActivatingSession = true
        Task { @MainActor [weak self] in
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playback, mode: .spokenAudio, policy: .longFormAudio)
                try await session.activate()
                guard let self else { return }
                self.isActivatingSession = false
                self.isSessionActive = true
                if self.wantsPlay {
                    self.player.defaultRate = self.rate
                    self.player.play()
                    self.updateNowPlayingInfo()
                }
            } catch {
                guard let self else { return }
                self.isActivatingSession = false
                self.wantsPlay = false
                self.onFailure?()
            }
        }
    }

    // MARK: - Audio Session & Remote Commands

    /// Session-level observers live for the player's lifetime so interruptions and
    /// route changes are handled even before the first item loads.
    private func observeSession() {
        let interruptions = Task { @MainActor [weak self] in
            let notifications = NotificationCenter.default.notifications(
                named: AVAudioSession.interruptionNotification
            )
            for await notification in notifications {
                self?.handleInterruption(notification)
            }
        }
        let routeChanges = Task { @MainActor [weak self] in
            let notifications = NotificationCenter.default.notifications(
                named: AVAudioSession.routeChangeNotification
            )
            for await notification in notifications {
                self?.handleRouteChange(notification)
            }
        }
        let resets = Task { @MainActor [weak self] in
            let notifications = NotificationCenter.default.notifications(
                named: AVAudioSession.mediaServicesWereResetNotification
            )
            for await _ in notifications {
                self?.handleMediaServicesReset()
            }
        }
        sessionTasks = [interruptions, routeChanges, resets]
    }

    private func handleMediaServicesReset() {
        isSessionActive = false
        isActivatingSession = false
        configureAudioSession()
        if wantsPlay { startPlayback() }
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio, policy: .longFormAudio)
        } catch {
            onFailure?()
        }
    }

    private func configureRemoteCommands() {
        let commandCenter = MPRemoteCommandCenter.shared()

        // Play/pause/skip commands are handled by AudiobookPlayerService so the UI,
        // progress saving and Now Playing state stay in sync.
        commandCenter.playCommand.isEnabled = true
        commandCenter.pauseCommand.isEnabled = true
        commandCenter.changePlaybackPositionCommand.isEnabled = true

        commandCenter.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let positionEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            let position: Double = positionEvent.positionTime
            Task { @MainActor in
                self?.seek(to: position)
            }
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentElapsed
        info[MPNowPlayingInfoPropertyPlaybackRate] = player.rate
        if let currentDuration {
            info[MPMediaItemPropertyPlaybackDuration] = currentDuration
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    // MARK: - Observation & Cleanup

    private func startObserving(item: AVPlayerItem) {
        let interval = CMTime(seconds: 1, preferredTimescale: 600)
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self, time.isNumeric else { return }
                self.currentElapsed = max(0, time.seconds)

                // Duration can become available or refine after initial load
                if self.currentDuration == nil,
                   let itemSeconds = self.player.currentItem?.duration.seconds,
                   itemSeconds.isFinite, itemSeconds > 0 {
                    self.currentDuration = itemSeconds
                }

                self.onTimeUpdate?(self.currentElapsed, self.currentDuration)
            }
        }

        observationTask = Task { [weak self] in
            guard let self else { return }

            await withTaskGroup(of: Void.self) { group in
                // Item status: failure and duration once ready
                group.addTask { @MainActor [weak self] in
                    guard let self else { return }
                    for await status in self.itemStatusStream(for: item) {
                        if status == .failed {
                            self.onFailure?()
                            return
                        }
                        if status == .readyToPlay {
                            let seconds = item.duration.seconds
                            if seconds.isFinite, seconds > 0 {
                                self.currentDuration = seconds
                            }
                            self.onTimeUpdate?(self.currentElapsed, self.currentDuration)
                            self.updateNowPlayingInfo()
                        }
                    }
                }

                // Track / episode finished
                group.addTask { @MainActor [weak self] in
                    let notifications = NotificationCenter.default.notifications(
                        named: .AVPlayerItemDidPlayToEndTime,
                        object: item
                    )
                    for await _ in notifications {
                        self?.updateNowPlayingInfo()
                        self?.onItemEnded?()
                    }
                }
            }
        }
    }

    private func itemStatusStream(for item: AVPlayerItem) -> AsyncStream<AVPlayerItem.Status> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let observation = item.observe(\.status, options: [.initial, .new]) { observedItem, _ in
                continuation.yield(observedItem.status)
            }
            continuation.onTermination = { _ in
                observation.invalidate()
            }
        }
    }

    private func handleInterruption(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: typeValue) else { return }

        if type == .began {
            isSessionActive = false
            isActivatingSession = false
            pause()
            onExternalPause?()
        } else if type == .ended,
                  let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt {
            let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
            if options.contains(.shouldResume) {
                play()
                onExternalPlay?()
            }
        }
    }

    private func handleRouteChange(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let reasonValue = userInfo[AVAudioSessionRouteChangeReasonKey] as? UInt,
              let reason = AVAudioSession.RouteChangeReason(rawValue: reasonValue) else { return }

        if reason == .oldDeviceUnavailable {
            pause()
            onExternalPause?()
        }
    }

    private func cleanupCurrentItem() {
        loadTask?.cancel()
        loadTask = nil

        observationTask?.cancel()
        observationTask = nil

        if let token = timeObserverToken {
            player.removeTimeObserver(token)
            timeObserverToken = nil
        }
    }
}
