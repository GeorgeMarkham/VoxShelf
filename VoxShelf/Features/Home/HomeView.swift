import SwiftUI

struct HomeView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var recents: [ProgressSnapshot] = []
    @State private var saved: [SavedBookSnapshot] = []

    var body: some View {
        let current: ProgressSnapshot? = recents.first

        BookSplitView {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    if let current {
                        NowListeningCard(record: current)
                    }
                    BookshelfSection(saved: saved)
                    RecentlyPlayedSection(records: recents)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .padding(.bottom, env.player.isPlaying ? 76 : 16) // 64 + 12
                .animation(.interactiveSpring, value: env.player.isPlaying)
            }
            .background(AppBackground())
            .navigationTitle("VoxShelf")
        }
        .task {
            recents = await env.library.recentProgress(limit: 12)
            saved = await env.library.savedBooks()
        }
        .onChange(of: env.library.revision) {
            Task {
                recents = await env.library.recentProgress(limit: 12)
                saved = await env.library.savedBooks()
            }
        }
    }
}

// MARK: - Now listening

private struct NowListeningCard: View {
    @Environment(AppEnvironment.self) private var env
    let record: ProgressSnapshot

    private var isActive: Bool { env.player.currentBook?.id == record.bookId }
    private var isPlaying: Bool { isActive && env.player.isPlaying }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Now Listening", systemImage: "headphones")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
            HStack(alignment: .top, spacing: 16) {
                BookCoverView(bookId: record.bookId, title: record.bookTitle, width: 80)
                VStack(alignment: .leading, spacing: 6) {
                    Text(record.bookTitle)
                        .font(.system(.title3, design: .serif, weight: .bold))
                    Text(record.sectionTitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(Theme.formatTime(record.elapsedSeconds))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    ProgressView(value: record.progressFraction)
                        .tint(Theme.accent)
                        .accessibilityLabel("Chapter progress")
                        .accessibilityValue("\(Int(record.progressFraction * 100)) percent")
                }
            }
                    Button {
                        if isActive {
                            env.player.togglePlayPause()
                        } else {
                            env.resume(bookId: record.bookId)
                        }
                    } label: {
                Label(isPlaying ? "Pause" : "Resume", systemImage: isPlaying ? "pause.fill" : "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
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
        VStack(alignment: .leading, spacing: 12) {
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
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                }
                .background(alignment: .bottom) {
                    Theme.shelfGradient
                        .frame(height: 14)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .shadow(color: .black.opacity(0.3), radius: 3, y: 3)
                }
                .padding(.bottom, 6)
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
            BookCoverView(bookId: record.bookId, title: record.title, width: 100)
                .frame(minWidth: 44, minHeight: 44)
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

// MARK: - Recently played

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
                ForEach(records, id: \.bookId) { record in
                    RecentRow(record: record)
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
                BookCoverView(bookId: record.bookId, title: record.bookTitle, width: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(record.bookTitle)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("\(record.sectionTitle) • \(Theme.formatTime(record.elapsedSeconds))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ProgressView(value: record.progressFraction)
                        .tint(Theme.accent)
                }
                Spacer(minLength: 0)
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
