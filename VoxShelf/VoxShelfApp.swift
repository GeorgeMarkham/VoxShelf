import SwiftUI
import SwiftData

@main
struct VoxShelfApp: App {
    @State private var env = AppEnvironment()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(env)
                .tint(Theme.accent)
                .task { env.syncImportedBooks() }
        }
        .modelContainer(env.library.modelContainer)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                env.syncImportedBooks()
            }
            if newPhase == .inactive || newPhase == .background {
                env.player.flushProgress()
            }
        }
    }
}
