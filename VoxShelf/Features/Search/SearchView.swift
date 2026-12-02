import SwiftUI

struct SearchView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var model: SearchViewModel?

    var body: some View {
        NavigationStack {
            Group {
                if let model {
                    SearchContent(model: model)
                } else {
                    Color.clear
                }
            }
            .background(AppBackground())
            .navigationTitle("Search")
            .navigationDestination(for: Book.self) { book in
                BookDetailView(book: book)
            }
        }
        .task {
            if model == nil {
                model = SearchViewModel(api: env.catalog.api)
            }
        }
    }
}

private struct SearchContent: View {
    @Bindable var model: SearchViewModel

    var body: some View {
        VStack(spacing: 0) {
            SearchBar(model: model)
            ResultsArea(model: model)
        }
    }
}

private struct SearchBar: View {
    @Bindable var model: SearchViewModel

    var body: some View {
        HStack(spacing: 10) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Title or author", text: $model.query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { Task { await model.search() } }
                    .accessibilityIdentifier("search_text_field")
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

            Button {
                Task { await model.search() }
            } label: {
                Text("Search")
                    .fontWeight(.semibold)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("search_submit_button")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }
}

private struct ResultsArea: View {
    var model: SearchViewModel

    var body: some View {
        if model.isLoading {
            ProgressView("Searching…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let message = model.errorMessage {
            StatusView(symbol: "wifi.exclamationmark", text: message, actionTitle: "Try Again") {
                Task { await model.search() }
            }
        } else if model.results.isEmpty {
            StatusView(
                symbol: model.hasSearched ? "book.closed" : "text.book.closed",
                text: model.hasSearched
                    ? "No audiobooks matched your search."
                    : "Search public domain audiobooks by title.",
                actionTitle: nil,
                action: {}
            )
        } else {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(model.results) { book in
                        BookRow(book: book)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
        }
    }
}

private struct StatusView: View {
    let symbol: String
    let text: String
    let actionTitle: String?
    let action: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 44))
                .foregroundStyle(Theme.accent)
            Text(text)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            if let actionTitle {
                Button(actionTitle, action: action)
                    .buttonStyle(.bordered)
                    .frame(minHeight: 44)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct BookRow: View {
    @Environment(AppEnvironment.self) private var env
    let book: Book

    var body: some View {
        let offline: Bool = {
            if case .downloaded = env.downloads.state(for: book.id) { return true }
            return false
        }()
        NavigationLink(value: book) {
            HStack(spacing: 14) {
                BookCoverView(bookId: book.id, title: book.title, width: 52)
                VStack(alignment: .leading, spacing: 4) {
                    Text(book.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.leading)
                    Text(book.authorSummary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        if let time = book.totalTime, !time.isEmpty {
                            Label(time, systemImage: "clock")
                        }
                        if offline {
                            Label("Offline", systemImage: "arrow.down.circle.fill")
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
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
        .hoverEffect(.highlight)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("book_row_\(book.id)")
    }
}
