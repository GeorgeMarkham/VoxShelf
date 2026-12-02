import SwiftUI

extension Book {
    /// Rebuilds a lightweight `Book` from persisted summary fields.
    init(storedId: String, title: String, authorsSummary: String, totalTime: String? = nil) {
        let authors: [Author] = authorsSummary.isEmpty ? [] : [Author(firstName: nil, lastName: authorsSummary)]
        self.init(id: storedId, title: title, authors: authors, totalTime: totalTime)
    }
}

struct RootView: View {
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        TabView {
            HomeView()
                .safeAreaInset(edge: .bottom, spacing: 0) { MiniPlayerView() }
                .tabItem { Label("Home", systemImage: "books.vertical.fill") }
            SearchView()
                .safeAreaInset(edge: .bottom, spacing: 0) { MiniPlayerView() }
                .tabItem { Label("Search", systemImage: "magnifyingglass") }
        }
        .sheet(isPresented: Binding(
            get: { env.isNowPlayingPresented },
            set: { env.isNowPlayingPresented = $0 }
        )) {
            NowPlayingView()
        }
    }
}
