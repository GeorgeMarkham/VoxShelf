import SwiftUI
import UniformTypeIdentifiers

struct HomeView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var recents: [ProgressSnapshot] = []
    @State private var saved: [SavedBookSnapshot] = []
    @State private var isImporting = false

    private var importTypes: [UTType] {
        [UTType(filenameExtension: "m4b"), .mpeg4Audio, .audio].compactMap { $0 }
    }

    var body: some View {
        let current: ProgressSnapshot? = recents.first

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 26) {
                if let current {
                    NowListeningCard(record: current)
                }

                BookshelfSection(saved: saved)

                RecentlyPlayedSection(records: recents)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, env.player.currentBook != nil ? 112 : 24)
            .animation(.interactiveSpring, value: env.player.currentBook != nil)
        }
        .background(AppBackground())
        .navigationTitle("VoxShelf")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isImporting = true
                } label: {
                    Label("Import", systemImage: "square.and.arrow.down")
                }
                .accessibilityIdentifier("import_audiobook_button")
            }
        }
        .fileImporter(isPresented: $isImporting, allowedContentTypes: importTypes) { result in
            if case .success(let url) = result {
                env.importAudiobook(from: url)
            }
        }
        .task {
            await refreshLibrary()
        }
        .onChange(of: env.library.revision) {
            Task {
                await refreshLibrary()
            }
        }
    }

    private func refreshLibrary() async {
        async let fetchedRecents = env.library.recentProgress(limit: 12)
        async let fetchedSaved = env.library.savedBooks()
        recents = await fetchedRecents
        saved = await fetchedSaved
    }
}

// MARK: - Now Listening

private struct NowListeningCard: View {
    @Environment(AppEnvironment.self) private var env
    let record: ProgressSnapshot

    private var isActive: Bool { env.player.currentBook?.id == record.bookId }
    private var isPlaying: Bool { isActive && env.player.isPlaying }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Now Listening", systemImage: "headphones")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)

            HStack(alignment: .top, spacing: 16) {
                BookCoverView(
                    bookId: record.bookId,
                    title: record.bookTitle,
                    isThumbnail: true,
                    cornerRadius: 4
                )
                .frame(width: 96)

                VStack(alignment: .leading, spacing: 6) {
                    Text(record.bookTitle)
                        .font(.system(.title3, design: .serif, weight: .bold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)

                    Text(record.sectionTitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)

                    Text(Theme.formatTime(record.elapsedSeconds))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)

                    ProgressView(value: record.progressFraction)
                        .tint(Theme.accent)
                        .accessibilityLabel("Chapter progress")
                        .accessibilityValue("\(Int(record.progressFraction * 100)) percent")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button {
                if isActive {
                    env.player.togglePlayPause()
                } else {
                    env.resume(bookId: record.bookId)
                }
            } label: {
                Label(
                    isPlaying ? "Pause" : "Resume",
                    systemImage: isPlaying ? "pause.fill" : "play.fill"
                )
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .accessibilityIdentifier("resume_playback_button")
            .accessibilityLabel("Resume \(record.bookTitle), \(record.sectionTitle)")
            .sensoryFeedback(.impact, trigger: isPlaying)
        }
        .card()
        .accessibilityIdentifier("continue_listening_card")
    }
}

// MARK: - Bookshelf

private struct BookshelfSection: View {
    let saved: [SavedBookSnapshot]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your Bookshelf")
                .font(.title2.weight(.bold))

            if saved.isEmpty {
                EmptyShelfView()
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .bottom, spacing: 16) {
                        ForEach(saved, id: \.bookId) { record in
                            ShelfBookButton(record: record)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 10)
                }
                .background(alignment: .bottom) {
                    Theme.shelfGradient
                        .frame(height: 12)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .shadow(color: .black.opacity(0.35), radius: 4, y: 3)
                }
                .padding(.bottom, 4)
                .accessibilityIdentifier("bookshelf")
            }
        }
    }
}

private struct ShelfBookButton: View {
    @Environment(\.openBook) private var openBook
    let record: SavedBookSnapshot

    var body: some View {
        Button {
            openBook(Book(
                storedId: record.bookId,
                title: record.title,
                authorsSummary: record.authorsSummary,
                totalTime: record.totalTime
            ))
        } label: {
            BookCoverView(
                bookId: record.bookId,
                title: record.title,
                isThumbnail: true,
                cornerRadius: 3.5
            )
            .frame(width: 88)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(record.title) by \(record.authorsSummary)")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("shelf_book_\(record.bookId)")
    }
}

private struct EmptyShelfView: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "books.vertical")
                .font(.largeTitle)
                .foregroundStyle(Theme.accent)
            Text("Your shelf is empty. Save audiobooks from search to keep them here.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .card()
    }
}

// MARK: - Recently Played

private struct RecentlyPlayedSection: View {
    let records: [ProgressSnapshot]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recently Played")
                .font(.title2.weight(.bold))

            if records.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.largeTitle)
                        .foregroundStyle(Theme.accent)
                    Text("Books you listen to will show up here.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .card()
            } else {
                VStack(spacing: 10) {
                    ForEach(records, id: \.bookId) { record in
                        RecentRow(record: record)
                    }
                }
            }
        }
    }
}

private struct RecentRow: View {
    @Environment(\.openBook) private var openBook
    let record: ProgressSnapshot

    var body: some View {
        Button {
            openBook(Book(
                storedId: record.bookId,
                title: record.bookTitle,
                authorsSummary: record.authorsSummary
            ))
        } label: {
            HStack(spacing: 14) {
                BookCoverView(
                    bookId: record.bookId,
                    title: record.bookTitle,
                    isThumbnail: true,
                    cornerRadius: 3.5
                )
                .frame(width: 54)

                VStack(alignment: .leading, spacing: 4) {
                    Text(record.bookTitle)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text("\(record.sectionTitle) • \(Theme.formatTime(record.elapsedSeconds))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    ProgressView(value: record.progressFraction)
                        .tint(Theme.accent)
                        .padding(.top, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .frame(minHeight: 44)
            .card()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("recent_\(record.bookId)")
    }
}
