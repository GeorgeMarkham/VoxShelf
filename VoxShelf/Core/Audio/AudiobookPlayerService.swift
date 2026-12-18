import Foundation
import MediaPlayer
import Observation

@MainActor @Observable
final class AudiobookPlayerService {
    static let speedOptions: [Float] = [0.75, 1.0, 1.25, 1.5, 2.0]

    private(set) var currentBook: BookDetail?
    private(set) var sectionIndex: Int = 0
    private(set) var isPlaying: Bool = false
    private(set) var isPlayingOffline: Bool = false
    private(set) var elapsed: Double = 0
    private(set) var duration: Double = 0
    private(set) var rate: Float = 1.0
    /// Plain-language playback problem for the UI; nil when healthy.
    var playbackError: String?

    @ObservationIgnored private let player: AudioPlayerProtocol
    @ObservationIgnored private let library: LibraryStore
    @ObservationIgnored private let storageRoot: URL
    @ObservationIgnored private let files: OfflineFileStore

    @ObservationIgnored private var playbackToken: UInt64 = 0
    @ObservationIgnored private var offlineCheckTask: Task<Void, Never>?
    @ObservationIgnored private var saveTask: Task<Void, Never>?
    @ObservationIgnored private var periodicSaveTask: Task<Void, Never>?
    @ObservationIgnored private var pausedAt: Date?

    // Cached Now Playing state to avoid dictionary rebuilds & string allocations
    @ObservationIgnored private var lastNPBookId: String?
    @ObservationIgnored private var lastNPSectionIndex: Int = -1
    @ObservationIgnored private var lastNPTitle: String?
    @ObservationIgnored private var lastNPElapsed: Double = -.infinity
    @ObservationIgnored private var lastNPPlaying: Bool?
    @ObservationIgnored private var lastNPRate: Float = -.infinity
    @ObservationIgnored private var remoteConfigured = false
    
    @ObservationIgnored private var cachedArtworkBookId: String?
    @ObservationIgnored private var cachedArtwork: UIImage?
    @ObservationIgnored private var artworkLoadTask: Task<Void, Never>?

    @ObservationIgnored private var isAdvancingChapter = false

    private static let elapsedDeltaThreshold: Double = 0.25
    private static let durationDeltaThreshold: Double = 0.5
    private static let nowPlayingElapsedThreshold: Double = 1.0
    private static let periodicSaveInterval: Duration = .seconds(5)

    init(player: AudioPlayerProtocol, library: LibraryStore, storageRoot: URL) {
        self.player = player
        self.library = library
        self.storageRoot = storageRoot
        self.files = OfflineFileStore(root: storageRoot)
        wire()
    }

    var currentSection: ChapterSection? {
        guard let book = currentBook, book.sections.indices.contains(sectionIndex) else { return nil }
        return book.sections[sectionIndex]
    }

    /// Where the current chapter ends inside its shared file; nil for the last chapter or whole-file chapters.
    private var currentChapterEnd: Double? {
        guard let book = currentBook else { return nil }
        let next = sectionIndex + 1
        guard book.sections.indices.contains(next) else { return nil }
        return book.sections[next].fileOffsetSeconds
    }

    // MARK: Wiring

    private func wire() {
        player.onTimeUpdate = { [weak self] fileSeconds, fileTotal in
            guard let self, fileSeconds.isFinite, fileSeconds >= 0 else { return }

            var seconds = fileSeconds
            var total = fileTotal
            if let start = self.currentSection?.fileOffsetSeconds {
                // Chapter inside a shared file: report time relative to the chapter.
                if let end = self.currentChapterEnd, fileSeconds >= end {
                    if !self.isAdvancingChapter {
                        self.isAdvancingChapter = true
                        self.advanceChapter()
                    }
                    return
                }
                seconds = max(fileSeconds - start, 0)
                total = nil
            }

            if let total, total.isFinite, total > 0, abs(self.duration - total) >= Self.durationDeltaThreshold {
                self.duration = total
            }

            let clamped = self.duration > 0 ? min(seconds, self.duration) : seconds
            if abs(self.elapsed - clamped) >= Self.elapsedDeltaThreshold {
                self.elapsed = clamped
                self.updateNowPlaying()
            }
        }

        player.onFailure = { [weak self] in
            guard let self else { return }
            self.playbackToken &+= 1
            self.offlineCheckTask?.cancel()
            self.cancelPeriodicSave()
            self.player.pause()
            if self.isPlaying { self.isPlaying = false }
            self.playbackError = "This chapter couldn't be played. Check your connection and try again."
            self.updateNowPlaying(force: true)
        }

        player.onItemEnded = { [weak self] in
            self?.advanceChapter()
        }

        player.onExternalPause = { [weak self] in
            self?.pause()
        }

        player.onExternalPlay = { [weak self] in
            self?.play()
        }

        configureRemoteCommands()
    }

    private func configureRemoteCommands() {
        guard !remoteConfigured else { return }
        remoteConfigured = true

        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.togglePlayPauseCommand.isEnabled = true
        center.skipForwardCommand.isEnabled = true
        center.skipBackwardCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.play() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlayPause() }
            return .success
        }
        center.skipForwardCommand.preferredIntervals = [15]
        center.skipForwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skip(by: 15) }
            return .success
        }
        center.skipBackwardCommand.preferredIntervals = [15]
        center.skipBackwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skip(by: -15) }
            return .success
        }
    }

    // MARK: Resolution

    private func resolveOfflineURL(bookId: String, index: Int) async -> URL? {
        guard let record = await library.downloadedChapter(bookId: bookId, sectionIndex: index) else {
            return nil
        }
        let relativePath = record.relativeFilePath
        let exists = await files.existingChapterIndexes(paths: [index: relativePath]).contains(index)
        guard exists else { return nil }
        return storageRoot.appendingPathComponent(relativePath)
    }

    // MARK: Commands

    func play(book: BookDetail, sectionIndex index: Int, startAt seconds: Double = 0) async {
        guard book.sections.indices.contains(index) else {
            playbackError = "This chapter isn't available to play."
            return
        }

        playbackToken &+= 1
        let token = playbackToken
        offlineCheckTask?.cancel()

        // Snapshot outgoing progress before overwriting currentBook/sectionIndex.
        if currentBook != nil {
            enqueueSave(notify: false)
        }

        let section = book.sections[index]
        let safeStart = seconds.isFinite ? max(seconds, 0) : 0
        let initialDuration = Double(section.playtimeSeconds ?? 0)

        if playbackError != nil { playbackError = nil }
        if currentBook?.id != book.id { currentBook = book }
        if sectionIndex != index { sectionIndex = index }
        if elapsed != safeStart { elapsed = safeStart }
        if duration != initialDuration { duration = initialDuration }
        pausedAt = nil
        isAdvancingChapter = false

        if let streamURL = section.streamURL {
            if isPlayingOffline { isPlayingOffline = false }
            if !isPlaying { isPlaying = true }

            loadAndStart(url: streamURL, startAt: safeStart)
            schedulePeriodicSave(token: token)
            updateNowPlaying(force: true)

            // Upgrade to cached local audio asynchronously without delaying stream start.
            offlineCheckTask = Task { [weak self] in
                guard let self, !Task.isCancelled else { return }
                guard let localURL = await self.resolveOfflineURL(bookId: book.id, index: index) else { return }
                guard !Task.isCancelled,
                      self.playbackToken == token,
                      self.currentBook?.id == book.id,
                      self.sectionIndex == index else { return }

                let resumePos = max(self.elapsed, safeStart)
                if !self.isPlayingOffline { self.isPlayingOffline = true }
                self.loadAndStart(url: localURL, startAt: resumePos)
                self.updateNowPlaying(force: true)
            }
        } else {
            guard let localURL = await resolveOfflineURL(bookId: book.id, index: index) else {
                guard self.playbackToken == token else { return }
                if self.isPlaying { self.isPlaying = false }
                self.cancelPeriodicSave()
                self.playbackError = "This chapter isn't available to play."
                self.updateNowPlaying(force: true)
                return
            }
            guard !Task.isCancelled, self.playbackToken == token else { return }

            if !isPlayingOffline { isPlayingOffline = true }
            if !isPlaying { isPlaying = true }
            loadAndStart(url: localURL, startAt: safeStart)
            schedulePeriodicSave(token: token)
            updateNowPlaying(force: true)
        }
    }

    @inline(__always)
    private func loadAndStart(url: URL, startAt seconds: Double) {
        player.load(url: url, startAt: seconds + (currentSection?.fileOffsetSeconds ?? 0))
        player.setRate(rate)
        player.play()
    }

    func resume(book: BookDetail) async {
        guard let saved = await library.progress(for: book.id) else {
            await play(book: book, sectionIndex: 0)
            return
        }
        var start = saved.elapsedSeconds
        if Date().timeIntervalSince(saved.updatedAt) > 300 {
            start = max(start - 3, 0)
        }
        let index = min(max(saved.sectionIndex, 0), max(book.sections.count - 1, 0))
        await play(book: book, sectionIndex: index, startAt: start)
    }

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            play()
        }
    }

    func play() {
        guard currentBook != nil else { return }
        if playbackError != nil { playbackError = nil }
        player.setRate(rate)
        player.play()
        if !isPlaying { isPlaying = true }
        pausedAt = nil
        schedulePeriodicSave(token: playbackToken)
        updateNowPlaying(force: true)
    }

    func pause() {
        guard isPlaying else { return }
        player.pause()
        isPlaying = false
        pausedAt = Date()
        cancelPeriodicSave()
        enqueueSave(notify: true)
        updateNowPlaying(force: true)
    }

    func seek(to seconds: Double) {
        guard seconds.isFinite else { return }
        let upper = duration > 0 ? duration : max(seconds, 0)
        let target = min(max(seconds, 0), upper)
        player.seek(to: target + (currentSection?.fileOffsetSeconds ?? 0))
        if elapsed != target { elapsed = target }
        enqueueSave(notify: false)
        updateNowPlaying(force: true)
    }

    func skip(by delta: Double) {
        guard delta.isFinite else { return }
        seek(to: elapsed + delta)
    }

    func setRate(_ newRate: Float) {
        guard newRate.isFinite, newRate > 0, rate != newRate else { return }
        rate = newRate
        player.setRate(newRate)
        updateNowPlaying(force: true)
    }

    private func advanceChapter() {
        guard let book = currentBook else { return }
        let next = sectionIndex + 1
        if next < book.sections.count {
            Task { [weak self] in
                await self?.play(book: book, sectionIndex: next)
            }
        } else {
            if isPlaying { isPlaying = false }
            cancelPeriodicSave()
            player.pause()
            enqueueSave(notify: true)
            updateNowPlaying(force: true)
        }
    }

    // MARK: Persistence

    private func schedulePeriodicSave(token: UInt64) {
        periodicSaveTask?.cancel()
        periodicSaveTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: Self.periodicSaveInterval)
                } catch {
                    return
                }
                guard !Task.isCancelled,
                      let self,
                      self.playbackToken == token,
                      self.isPlaying else { return }
                self.enqueueSave(notify: false)
            }
        }
    }

    private func cancelPeriodicSave() {
        periodicSaveTask?.cancel()
        periodicSaveTask = nil
    }

    func flushProgress(notify: Bool = true) {
        enqueueSave(notify: notify)
    }

    private func enqueueSave(notify: Bool) {
        guard let book = currentBook, let section = currentSection else { return }

        let bookId = book.id
        let bookTitle = book.title
        let authorsSummary = book.authorSummary
        let secIndex = sectionIndex
        let sectionTitle = section.title
        let elapsedSeconds = elapsed
        let totalSectionSeconds = duration > 0 ? duration : nil

        saveTask?.cancel()
        saveTask = Task { [weak self] in
            guard let self, !Task.isCancelled else { return }
            await self.library.saveProgress(
                bookId: bookId,
                bookTitle: bookTitle,
                authorsSummary: authorsSummary,
                sectionIndex: secIndex,
                sectionTitle: sectionTitle,
                elapsedSeconds: elapsedSeconds,
                totalSectionSeconds: totalSectionSeconds,
                notify: notify
            )
        }
    }

    // MARK: Now Playing

    private func updateNowPlaying(force: Bool = false) {
        guard let book = currentBook, let section = currentSection else { return }

        let artworkChanged = cachedArtworkBookId != book.id && cachedArtwork != nil
        let metadataChanged =
            lastNPBookId != book.id ||
            lastNPSectionIndex != sectionIndex ||
            lastNPTitle != section.title ||
            artworkChanged

        let stateChanged =
            metadataChanged ||
            lastNPPlaying != isPlaying ||
            lastNPRate != rate

        let elapsedChanged = abs(elapsed - lastNPElapsed) >= Self.nowPlayingElapsedThreshold

        guard force || stateChanged || elapsedChanged else { return }

        lastNPBookId = book.id
        lastNPSectionIndex = sectionIndex
        lastNPTitle = section.title
        lastNPElapsed = elapsed
        lastNPPlaying = isPlaying
        lastNPRate = rate

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: section.title,
            MPMediaItemPropertyAlbumTitle: book.title,
            MPMediaItemPropertyArtist: book.authorSummary,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(rate) : 0.0
        ]

        if cachedArtworkBookId == book.id, let image = cachedArtwork {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in
                image
            }
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = isPlaying ? .playing : .paused

        ensureArtworkLoaded(for: book)
    }

    private func ensureArtworkLoaded(for book: BookDetail) {
        guard let coverURL = book.coverURL else {
            if cachedArtworkBookId == book.id {
                cachedArtworkBookId = nil
                cachedArtwork = nil
            }
            return
        }

        // Already loaded for this book—no need to re-fetch on time ticks.
        if cachedArtworkBookId == book.id, cachedArtwork != nil {
            return
        }

        // Avoid starting duplicate concurrent downloads for the same book.
        guard artworkLoadTask == nil else { return }

        let bookId = book.id
        artworkLoadTask = Task { [weak self] in
            defer { self?.artworkLoadTask = nil }
            do {
                let (data, _) = try await URLSession.shared.data(from: coverURL)
                guard !Task.isCancelled, let self, let image = UIImage(data: data) else { return }
                guard self.currentBook?.id == bookId else { return }

                self.cachedArtworkBookId = bookId
                self.cachedArtwork = image
                self.updateNowPlaying(force: true)
            } catch {
                guard !Task.isCancelled else { return }
                print("Failed to load remote artwork: \(error.localizedDescription)")
            }
        }
    }
}
