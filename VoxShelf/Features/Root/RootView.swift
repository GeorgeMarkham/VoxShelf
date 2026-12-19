import SwiftUI

extension Book {
    /// Rebuilds a lightweight `Book` from persisted summary fields.
    init(storedId: String, title: String, authorsSummary: String, totalTime: String? = nil) {
        let authors: [Author] = authorsSummary.isEmpty ? [] : [Author(firstName: nil, lastName: authorsSummary)]
        self.init(id: storedId, title: title, authors: authors, totalTime: totalTime)
    }
}

enum RootTab: Hashable {
    case home
    case search
    case settings
}

struct RootView: View {
    @Environment(AppEnvironment.self) private var env
    @AppStorage("selectedReadingTheme") private var selectedReadingTheme = "velaris"
    @AppStorage("customReadingThemes") private var customThemeData = Data()
    @State private var selectedTab: RootTab = .home
    @State private var selectedBook: Book?
    @State private var homePath: [Book] = []

    private var themeKey: String {
        "\(selectedReadingTheme)-\(customThemeData.hashValue)"
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Home", systemImage: "books.vertical.fill", value: RootTab.home) {
                NavigationStack(path: $homePath) {
                    HomeView()
                        .id(themeKey)
                        .navigationDestination(for: Book.self) { book in
                            BookDetailView(book: book)
                        }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { MiniPlayerView() }
            }

            Tab("Search", systemImage: "magnifyingglass", value: RootTab.search) {
                SearchView()
                    .id(themeKey)
                    .safeAreaInset(edge: .bottom, spacing: 0) { MiniPlayerView() }
            }

            Tab("Settings", systemImage: "gearshape.fill", value: RootTab.settings) {
                SettingsView()
                    .safeAreaInset(edge: .bottom, spacing: 0) { MiniPlayerView() }
            }
        }
        .preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: selectedReadingTheme)
        .environment(\.openBook, OpenBookAction { book in
            selectedTab = .home
            selectedBook = book
            if homePath.last != book {
                homePath = [book]
            }
        })
        .sheet(isPresented: Binding(
            get: { env.isNowPlayingPresented },
            set: { env.isNowPlayingPresented = $0 }
        )) {
            NowPlayingView()
                .id(themeKey)
                .environment(env)
        }
        .alert(
            "Playback Problem",
            isPresented: Binding(
                get: { env.player.playbackError != nil && !env.isNowPlayingPresented },
                set: { if !$0 { env.player.playbackError = nil } }
            ),
            actions: { Button("OK", role: .cancel) {} },
            message: { Text(env.player.playbackError ?? "") }
        )
    }
}
