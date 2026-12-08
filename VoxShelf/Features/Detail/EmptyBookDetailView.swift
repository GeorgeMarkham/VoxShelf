import SwiftUI

struct EmptyBookDetailView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.openBook) private var openBook

    var onBrowseSearch: (() -> Void)? = nil

    @State private var quickBooks: [Book] = []
    @State private var queryText: String = ""
    @FocusState private var isSearchFocused: Bool

    private var trimmedQuery: String {
        queryText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var matchingLibraryBooks: [Book] {
        guard !trimmedQuery.isEmpty else { return Array(quickBooks.prefix(4)) }
        return quickBooks.filter {
            $0.title.localizedCaseInsensitiveContains(trimmedQuery) ||
            $0.authorSummary.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    var body: some View {
        ZStack {
            AppBackground()

            VStack(spacing: 16) {
                header

                if let currentBook = env.player.currentBook {
                    Button {
                        env.isNowPlayingPresented = true
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "headphones")
                            Text("Continue \(currentBook.title)")
                                .lineLimit(1)
                        }
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                }

                filterBar
                resultsSection
                bottomActions
            }
            .padding(24)
            .frame(maxWidth: 440)
            .card()
            .padding(24)
        }
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadQuickBooks()
        }
        .onChange(of: env.library.revision) {
            Task { await loadQuickBooks() }
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.14))
                    .frame(width: 60, height: 60)

                Image(systemName: "books.vertical")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }

            Text("Select a Book")
                .font(.system(.title3, design: .serif, weight: .bold))
                .foregroundStyle(.primary)

            Text("Tap a book below to open its chapters, or filter your saved and recent books.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .font(.subheadline)

            TextField("Filter saved or recent books…", text: $queryText)
                .textFieldStyle(.plain)
                .font(.subheadline)
                .focused($isSearchFocused)
                .autocorrectionDisabled()
                .submitLabel(.done)

            if !queryText.isEmpty {
                Button {
                    queryText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear filter")
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 42)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var resultsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel(trimmedQuery.isEmpty ? "Quick Pick" : "Matching Saved & Recent")

            if matchingLibraryBooks.isEmpty {
                VStack(spacing: 8) {
                    Text("No saved or recent books match \"\(trimmedQuery)\".")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)

                    if let onBrowseSearch {
                        Button("Search Full Catalog") {
                            onBrowseSearch()
                        }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.bordered)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            } else {
                ForEach(matchingLibraryBooks, id: \.id) { book in
                    bookRow(book)
                }
            }
        }
    }

    private var bottomActions: some View {
        HStack(spacing: 10) {
            if !quickBooks.isEmpty {
                Button {
                    openRandomBook()
                } label: {
                    Label("Surprise Me", systemImage: "shuffle")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 42)
                }
                .buttonStyle(.bordered)
            }

            if let onBrowseSearch {
                Button {
                    onBrowseSearch()
                } label: {
                    Label("Full Search", systemImage: "magnifyingglass")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 42)
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
    }

    private func bookRow(_ book: Book) -> some View {
        Button {
            openBook(book)
        } label: {
            HStack(spacing: 12) {
                BookCoverView(
                    bookId: book.id,
                    title: book.title,
                    isThumbnail: true,
                    cornerRadius: 3
                )
                .frame(width: 30)

                VStack(alignment: .leading, spacing: 2) {
                    Text(book.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(book.authorSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: 44)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
    }

    private func loadQuickBooks() async {
        async let fetchedSaved = env.library.savedBooks()
        async let fetchedRecents = env.library.recentProgress(limit: 8)

        let savedBooks = await fetchedSaved
        let recentBooks = await fetchedRecents

        var seen = Set<String>()
        var combined: [Book] = []

        for item in savedBooks where seen.insert(item.bookId).inserted {
            combined.append(Book(
                storedId: item.bookId,
                title: item.title,
                authorsSummary: item.authorsSummary,
                totalTime: item.totalTime
            ))
        }

        for item in recentBooks where seen.insert(item.bookId).inserted {
            combined.append(Book(
                storedId: item.bookId,
                title: item.bookTitle,
                authorsSummary: item.authorsSummary
            ))
        }

        quickBooks = combined
    }

    private func openRandomBook() {
        let sourcePool = matchingLibraryBooks.isEmpty ? quickBooks : matchingLibraryBooks
        guard !sourcePool.isEmpty else { return }

        let currentId = env.player.currentBook?.id
        let candidates = sourcePool.filter { $0.id != currentId }
        let chosen = (candidates.isEmpty ? sourcePool : candidates).randomElement()

        guard let randomBook = chosen else { return }
        openBook(randomBook)
    }
}
