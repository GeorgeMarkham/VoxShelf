import SwiftUI

struct BookDetailView: View {
    @Environment(AppEnvironment.self) private var env
    let book: Book
    @State private var model: BookDetailViewModel?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                DetailHeader(book: book)

                if let model {
                    if let detail = model.detail {
                        DetailActions(detail: detail)
                        DetailSynopsis(text: detail.description)
                        ChapterList(detail: detail)
                    } else if model.isLoading {
                        ProgressView("Loading chapters…")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                    } else if let message = model.errorMessage {
                        VStack(spacing: 12) {
                            Text(message)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.secondary)
                            Button("Try Again") {
                                Task { await model.load() }
                            }
                            .buttonStyle(.bordered)
                            .frame(minHeight: 44)
                        }
                        .frame(maxWidth: .infinity)
                        .card()
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, env.player.currentBook != nil ? 112 : 28)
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
        HStack(alignment: .top, spacing: 18) {
            BookCoverView(
                bookId: book.id,
                title: book.title,
                isThumbnail: false,
                cornerRadius: 4
            )
            .frame(width: 120)
            .shadow(color: .black.opacity(0.35), radius: 10, x: 0, y: 6)

            VStack(alignment: .leading, spacing: 8) {
                Text(book.title)
                    .font(.system(.title2, design: .serif, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(3)
                    .minimumScaleFactor(0.85)

                Text(book.authorSummary)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                if let time = book.totalTime, !time.isEmpty {
                    Label(time, systemImage: "clock")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 2)
        }
    }
}

private struct DetailSynopsis: View {
    let text: String?
    @State private var isExpanded = false

    private var plainText: String? {
        guard let text, !text.isEmpty else { return nil }
        let cleaned = text
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    var body: some View {
        if let plain = plainText {
            VStack(alignment: .leading, spacing: 8) {
                Text("About")
                    .font(.title3.weight(.bold))

                Text(plain)
                    .font(.subheadline)
                    .lineSpacing(3)
                    .foregroundStyle(.secondary)
                    .lineLimit(isExpanded ? nil : 7)

                if plain.count > 340 {
                    Button(isExpanded ? "Show Less" : "More") {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isExpanded.toggle()
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                    .buttonStyle(.plain)
                }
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
        VStack(spacing: 10) {
            Button {
                if isCurrentBook {
                    env.isNowPlayingPresented = true
                } else {
                    Task { await env.player.resume(book: detail) }
                }
            } label: {
                Label(playLabel, systemImage: isCurrentBook ? "waveform" : "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 48)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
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
        VStack(spacing: 8) {
            switch state {
            case .notDownloaded:
                Button {
                    env.downloads.downloadBook(detail)
                } label: {
                    Label("Download Audiobook", systemImage: "arrow.down.circle")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("download_book_button")

            case .downloading(let progress):
                HStack(spacing: 12) {
                    ProgressView(value: progress)
                        .tint(Theme.accent)
                    Text("\(Int(progress * 100))%")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Button("Cancel") {
                        env.downloads.cancelDownload(bookId: detail.id)
                    }
                    .font(.subheadline.weight(.medium))
                    .frame(minHeight: 44)
                }
                .padding(.horizontal, 12)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            case .downloaded(_, let bytes):
                HStack {
                    Label(
                        "Downloaded • \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))",
                        systemImage: "checkmark.circle.fill"
                    )
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.green)

                    Spacer()

                    Button(role: .destructive) {
                        env.downloads.deleteDownload(bookId: detail.id)
                    } label: {
                        Label("Remove", systemImage: "trash")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .accessibilityIdentifier("remove_download_button")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            case .failed(let reason):
                VStack(spacing: 6) {
                    Text(reason)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                    Button {
                        env.downloads.cancelDownload(bookId: detail.id)
                        env.downloads.downloadBook(detail)
                    } label: {
                        Label("Retry Download", systemImage: "arrow.clockwise")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("download_book_button")
                }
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
            Text("Chapters")
                .font(.title3.weight(.bold))
                .padding(.bottom, 2)

            ForEach(Array(detail.sections.enumerated()), id: \.offset) { index, section in
                ChapterRow(
                    detail: detail,
                    index: index,
                    section: section,
                    offline: downloaded.contains(index)
                )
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
            HStack(spacing: 14) {
                Text("\(index + 1)")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(isCurrent ? Theme.accent : .secondary)
                    .frame(width: 28, alignment: .trailing)

                VStack(alignment: .leading, spacing: 3) {
                    Text(section.title)
                        .font(.subheadline.weight(isCurrent ? .semibold : .medium))
                        .foregroundStyle(isCurrent ? Theme.accent : .primary)
                        .multilineTextAlignment(.leading)

                    if let seconds = section.playtimeSeconds {
                        Text(Theme.formatTime(Double(seconds)))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 8)

                if offline {
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if isCurrent {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.subheadline)
                        .foregroundStyle(Theme.accent)
                }
            }
            .frame(minHeight: 52)
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(
                isCurrent ? Theme.accent.opacity(0.12) : Color.clear,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .background(
                .regularMaterial,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chapter_row_\(index)")
    }
}
