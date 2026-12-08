import SwiftUI

struct SearchView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var model: SearchViewModel?
    @State private var path: [Book] = []

    var body: some View {
        NavigationStack(path: $path) {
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
        .environment(\.openBook, OpenBookAction { book in
            path.append(book)
        })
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
            HStack(spacing: 8) {
                SearchField(text: $model.query)
                FilterMenu(model: model)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            ResultsArea(model: model)
        }
        .onSubmit { Task { await model.search() } }
        .task(id: model.query) {
            let current = model.query.trimmingCharacters(in: .whitespacesAndNewlines)
            if current == model.lastSearchedQuery { return }
            try? await Task.sleep(for: .milliseconds(400))
            if Task.isCancelled { return }
            await model.search()
        }
    }
}

private struct SearchField: View {
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Title or author", text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, 12)
        .padding(.trailing, text.isEmpty ? 12 : 0)
        .frame(minHeight: 44)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

private struct FilterMenu: View {
    @Bindable var model: SearchViewModel

    var body: some View {
        Menu {
            Picker("Language", selection: $model.selectedLanguage) {
                Text("All languages").tag(String?.none)
                ForEach(model.availableLanguages, id: \.self) { lang in
                    Text(lang).tag(String?.some(lang))
                }
            }
            if model.activeFilterCount > 0 {
                Button("Reset Filters", role: .destructive) { model.resetFilters() }
            }
        } label: {
            Image(systemName: model.activeFilterCount > 0
                  ? "line.3.horizontal.decrease.circle.fill"
                  : "line.3.horizontal.decrease.circle")
                .frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel("Filter")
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
        } else if model.filteredResults.isEmpty {
            let filtered: Bool = !model.results.isEmpty
            StatusView(
                symbol: model.hasSearched ? "book.closed" : "text.book.closed",
                text: filtered
                    ? "No results match your filters."
                    : (model.hasSearched
                        ? "No audiobooks matched your search."
                        : "Search public domain audiobooks by title."),
                actionTitle: filtered ? "Reset Filters" : nil,
                action: { model.resetFilters() }
            )
        } else {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(model.filteredResults) { book in
                        BookRow(book: book)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
            }
            .scrollDismissesKeyboard(.interactively)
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
    @Environment(\.openBook) private var openBook
    let book: Book
    @State private var offline = false

    var body: some View {
        Button {
            openBook(book)
        } label: {
            HStack(spacing: 14) {
                BookCoverView(bookId: book.id, title: book.title, isThumbnail: true)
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
        .task(id: book.id) {
            if case .downloaded = await env.downloads.state(for: book.id) { offline = true }
            else { offline = false }
        }
        .onChange(of: env.downloads.states[book.id]) {
            Task {
                if case .downloaded = await env.downloads.state(for: book.id) { offline = true }
                else { offline = false }
            }
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("book_row_\(book.id)")
    }
}
