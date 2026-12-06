import SwiftUI

/// Opens a book in the detail column of the enclosing `BookSplitView`.
struct OpenBookAction {
    let open: (Book) -> Void

    func callAsFunction(_ book: Book) {
        open(book)
    }
}

private struct OpenBookKey: EnvironmentKey {
    static let defaultValue: OpenBookAction = OpenBookAction { _ in }
}

extension EnvironmentValues {
    var openBook: OpenBookAction {
        get { self[OpenBookKey.self] }
        set { self[OpenBookKey.self] = newValue }
    }
}

/// Two-column layout: list on the leading side, book detail on the trailing side.
/// Collapses to a single pushed column in compact width (iPhone, iPhone Duo outer display)
/// and shows both columns in regular width (iPad, iPhone Duo inner display).
/// The selected book lives here, so it survives pose and size changes.
struct BookSplitView<Sidebar: View>: View {
    private let sidebar: Sidebar
    @State private var selectedBook: Book?
    @State private var compactColumn: NavigationSplitViewColumn = .sidebar

    init(@ViewBuilder sidebar: () -> Sidebar) {
        self.sidebar = sidebar()
    }

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $compactColumn) {
            sidebar
                .environment(\.openBook, OpenBookAction { book in
                    selectedBook = book
                    compactColumn = .detail
                })
        } detail: {
            if let selectedBook {
                BookDetailView(book: selectedBook)
                    .id(selectedBook.id)
            } else {
                EmptyDetailPlaceholderView()
            }
        }
        .navigationSplitViewStyle(.balanced)
    }
}
