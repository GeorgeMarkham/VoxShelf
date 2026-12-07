import Foundation
import Observation
import MediaPlayer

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
    @ObservationIgnored private var progressSaveTask: Task<Void, Never>?
    @ObservationIgnored private var lastCheckpoint: Date = .distantPast
    @ObservationIgnored private var pausedAt: Date?
    @ObservationIgnored private var remoteConfigured = false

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

    // MARK: Wiring

    private func wire() {
        player.onTimeUpdate = { [weak self] seconds, total in
            guard let self else { return }
            if abs(self.elapsed - seconds) >= 0.25 { self.elapsed = seconds }
            if let total, abs(self.duration - total) >= 0.5 { self.duration = total }
            if self.isPlaying, Date().timeIntervalSince(self.lastCheckpoint) >= 5 {
                self.flushProgress(notify: false)
            }
        }
        player.onFailure = { [weak self] in
            guard let self else { return }
            self.player.pause()
            self.isPlaying = false
            self.playbackError = "This chapter couldn't be played. Check your connection and try again."
            self.updateNowPlaying()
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
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.play() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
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

    private func resolveURL(book: BookDetail, index: Int) async -> URL? {
        if let record = await library.downloadedChapter(bookId: book.id, sectionIndex: index) {
            let local = storageRoot.appendingPathComponent(record.relativeFilePath)
            if await files.existingChapterIndexes(paths: [index: record.relativeFilePath]).contains(index) {
                isPlayingOffline = true
                return local
            }
        }
        isPlayingOffline = false
        return book.sections[index].streamURL
    }

    // MARK: Commands

    func play(book: BookDetail, sectionIndex index: Int, startAt seconds: Double = 0) async {
        guard book.sections.indices.contains(index), let url = await resolveURL(book: book, index: index) else {
            playbackError = "This chapter isn't available to play."
            return
        }
        playbackError = nil
        let safeStart: Double = seconds.isFinite ? max(seconds, 0) : 0
        // Save the outgoing book's exact position first; otherwise returning to it resumes from the last 5s checkpoint.
        if currentBook != nil {
            flushProgress()
        }
        currentBook = book
        sectionIndex = index
        elapsed = safeStart
        duration = Double(book.sections[index].playtimeSeconds ?? 0)
        player.load(url: url, startAt: safeStart)
        player.setRate(rate)
        player.play()
        isPlaying = true
        pausedAt = nil
        flushProgress()
        updateNowPlaying()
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
        if isPlaying { pause() } else { play() }
    }

    func play() {
        guard currentBook != nil else { return }
        player.play()
        isPlaying = true
        pausedAt = nil
        updateNowPlaying()
    }

    func pause() {
        guard isPlaying else { return }
        player.pause()
        isPlaying = false
        pausedAt = Date()
        flushProgress()
        updateNowPlaying()
    }

    func seek(to seconds: Double) {
        guard seconds.isFinite else { return }
        let upper = duration > 0 ? duration : max(seconds, 0)
        let target = min(max(seconds, 0), upper)
        player.seek(to: target)
        elapsed = target
        flushProgress()
        updateNowPlaying()
    }

    func skip(by delta: Double) {
        seek(to: elapsed + delta)
    }

    func setRate(_ newRate: Float) {
        rate = newRate
        player.setRate(newRate)
        updateNowPlaying()
    }

    private func advanceChapter() {
        guard let book = currentBook else { return }
        let next = sectionIndex + 1
        if next < book.sections.count {
            Task { await play(book: book, sectionIndex: next) }
        } else {
            isPlaying = false
            player.pause()
            updateNowPlaying()
        }
    }

    func flushProgress(notify: Bool = true) {
        guard let book = currentBook, let section = currentSection else { return }
        lastCheckpoint = Date()
        let bookId = book.id
        let bookTitle = book.title
        let authorsSummary = book.authorSummary
        let sectionIndex = self.sectionIndex
        let sectionTitle = section.title
        let elapsedSeconds = elapsed
        let totalSectionSeconds = duration > 0 ? duration : nil
        progressSaveTask?.cancel()
        progressSaveTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await library.saveProgress(
                bookId: bookId,
                bookTitle: bookTitle,
                authorsSummary: authorsSummary,
                sectionIndex: sectionIndex,
                sectionTitle: sectionTitle,
                elapsedSeconds: elapsedSeconds,
                totalSectionSeconds: totalSectionSeconds,
                notify: notify
            )
        }
    }

    // MARK: Now Playing

    private func updateNowPlaying() {
        guard let book = currentBook, let section = currentSection else { return }
        var info: [String: Any] = [:]
        info[MPMediaItemPropertyTitle] = section.title
        info[MPMediaItemPropertyAlbumTitle] = book.title
        info[MPMediaItemPropertyArtist] = book.authorSummary
        info[MPMediaItemPropertyPlaybackDuration] = duration
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
        info[MPNowPlayingInfoPropertyPlaybackRate] = isPlaying ? Double(rate) : 0.0
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
