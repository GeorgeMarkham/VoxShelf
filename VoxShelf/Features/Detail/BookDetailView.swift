import SwiftUI

struct BookDetailView: View {
    @Environment(AppEnvironment.self) private var env
    let book: Book
    @State private var model: BookDetailViewModel?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                DetailHeader(book: book)
                if let model {
                    if let detail = model.detail {
                        DetailActions(detail: detail)
                        DetailSynopsis(text: detail.description)
                        ChapterList(detail: detail)
                    } else if model.isLoading {
                        ProgressView("Loading chapters…")
                            .frame(maxWidth: .infinity)
                    } else if let message = model.errorMessage {
                        VStack(spacing: 12) {
                            Text(message)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.secondary)
                            Button("Try Again") { Task { await model.load() } }
                                .buttonStyle(.bordered)
                                .frame(minHeight: 44)
                        }
                        .frame(maxWidth: .infinity)
                        .card()
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .background(AppBackground())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                BookmarkButton(book: book)
            }
            .visibilityPriority(.high)
        }
        .task {
            if model == nil {
                model = BookDetailViewModel(book: book, catalog: env.catalog)
            }
            await model?.load()
        }
    }
}

private struct BookmarkButton: View {
    @Environment(AppEnvironment.self) private var env
    let book: Book
    @State private var saved = false

    var body: some View {
        Button {
            Task {
                await env.library.toggleBookmark(
                    bookId: book.id,
                    title: book.title,
                    authorsSummary: book.authorSummary,
                    totalTime: book.totalTime
                )
                saved = await env.library.isBookmarked(bookId: book.id)
            }
        } label: {
            Label(saved ? "Saved" : "Save", systemImage: saved ? "bookmark.fill" : "bookmark")
        }
        .task {
            saved = await env.library.isBookmarked(bookId: book.id)
        }
        .onChange(of: env.library.revision) {
            Task { saved = await env.library.isBookmarked(bookId: book.id) }
        }
        .sensoryFeedback(.success, trigger: saved)
        .accessibilityIdentifier("bookmark_toggle_button")
        .accessibilityLabel(saved ? "Remove from Library" : "Save to Library")
    }
}

private struct DetailHeader: View {
    let book: Book

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            BookCoverView(bookId: book.id, title: book.title, width: 110)
            VStack(alignment: .leading, spacing: 8) {
                Text(book.title)
                    .font(.system(.title2, design: .serif, weight: .bold))
                Text(book.authorSummary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if let time = book.totalTime, !time.isEmpty {
                    Label(time, systemImage: "clock")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct DetailSynopsis: View {
    let text: String?

    var body: some View {
        if let text, !text.isEmpty {
            let plain: String = text
                .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            VStack(alignment: .leading, spacing: 8) {
                Text("About").font(.headline)
                Text(plain)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct DetailActions: View {
    @Environment(AppEnvironment.self) private var env
    let detail: BookDetail
    @State private var savedProgress: ProgressSnapshot?

    private var isCurrentBook: Bool {
        env.player.currentBook?.id == detail.id && env.player.isPlaying
    }

    private var playLabel: String {
        if isCurrentBook { return "Now Playing" }
        if let saved = savedProgress {
            return "Resume Chapter \(saved.sectionIndex + 1) • \(Theme.formatTime(saved.elapsedSeconds))"
        }
        return "Start Listening"
    }

    var body: some View {
        VStack(spacing: 12) {
            Button {
                if isCurrentBook {
                    env.isNowPlayingPresented = true
                } else {
                    Task { await env.player.resume(book: detail) }
                }
            } label: {
                Label(playLabel, systemImage: isCurrentBook ? "waveform" : "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("detail_primary_play_button")

            DownloadControl(detail: detail)
        }
        .task {
            savedProgress = await env.library.progress(for: detail.id)
        }
        .onChange(of: env.library.revision) {
            Task { savedProgress = await env.library.progress(for: detail.id) }
        }
    }
}

private struct DownloadControl: View {
    @Environment(AppEnvironment.self) private var env
    let detail: BookDetail
    @State private var state: DownloadState = .notDownloaded

    var body: some View {
        let taskKey = env.downloads.states[detail.id]
        VStack(spacing: 6) {
            switch state {
            case .notDownloaded:
                Button {
                    env.downloads.downloadBook(detail)
                } label: {
                    Label("Download Audiobook", systemImage: "arrow.down.circle")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("download_book_button")
            case .downloading(let progress):
                HStack {
                    ProgressView(value: progress)
                    Text("Downloading \(Int(progress * 100))%")
                        .font(.subheadline.monospacedDigit())
                    Button("Cancel") { env.downloads.cancelDownload(bookId: detail.id) }
                        .frame(minHeight: 44)
                }
            case .downloaded(_, let bytes):
                Label(
                    "Downloaded for Offline • \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))",
                    systemImage: "checkmark.circle.fill"
                )
                .font(.subheadline)
                .foregroundStyle(.green)
                Button(role: .destructive) {
                    env.downloads.deleteDownload(bookId: detail.id)
                } label: {
                    Label("Remove Download", systemImage: "trash")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("remove_download_button")
            case .failed(let reason):
                Text(reason)
                    .font(.subheadline)
                    .foregroundStyle(.red)
                Button {
                    env.downloads.cancelDownload(bookId: detail.id)
                    env.downloads.downloadBook(detail)
                } label: {
                    Label("Retry Download", systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("download_book_button")
            }
        }
        .task(id: taskKey) {
            state = await env.downloads.state(for: detail.id)
        }
        .animation(.spring(), value: state)
    }
}

private struct ChapterList: View {
    @Environment(AppEnvironment.self) private var env
    let detail: BookDetail
    @State private var downloaded: Set<Int> = []

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 8) {
            Text("Chapters").font(.headline)
            ForEach(Array(detail.sections.enumerated()), id: \.offset) { index, section in
                ChapterRow(detail: detail, index: index, section: section, offline: downloaded.contains(index))
            }
        }
        .task(id: detail.id) {
            downloaded = await env.downloads.downloadedIndexes(bookId: detail.id)
        }
        .onChange(of: env.library.revision) {
            Task { downloaded = await env.downloads.downloadedIndexes(bookId: detail.id) }
        }
    }
}

private struct ChapterRow: View {
    @Environment(AppEnvironment.self) private var env
    let detail: BookDetail
    let index: Int
    let section: ChapterSection
    let offline: Bool

    var body: some View {
        let isCurrent: Bool = env.player.currentBook?.id == detail.id && env.player.sectionIndex == index
        Button {
            Task { await env.player.play(book: detail, sectionIndex: index) }
        } label: {
            HStack(spacing: 12) {
                Text("\(index + 1)")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(isCurrent ? Theme.accent : .secondary)
                    .frame(minWidth: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(section.title)
                        .font(.subheadline.weight(isCurrent ? .semibold : .regular))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    if let seconds = section.playtimeSeconds {
                        Text(Theme.formatTime(Double(seconds)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                if offline {
                    Image(systemName: "arrow.down.circle.fill").foregroundStyle(.secondary)
                }
                if isCurrent {
                    Image(systemName: "speaker.wave.2.fill").foregroundStyle(Theme.accent)
                }
            }
            .frame(minHeight: 44)
            .padding(.horizontal, 12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chapter_row_\(index)")
    }
}
