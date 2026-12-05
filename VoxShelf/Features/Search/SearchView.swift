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
        ResultsArea(model: model)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    FilterMenu(model: model)
                }
            }
            .searchable(text: $model.query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Title or author")
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .onSubmit(of: .search) { Task { await model.search() } }
            .task(id: model.query) {
                let current = model.query.trimmingCharacters(in: .whitespacesAndNewlines)
                if current == model.lastSearchedQuery { return }
                try? await Task.sleep(for: .milliseconds(400))
                if Task.isCancelled { return }
                await model.search()
            }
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
            Picker("Length", selection: $model.lengthFilter) {
                ForEach(LengthFilter.allCases) { option in
                    Text(option.rawValue).tag(option)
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
