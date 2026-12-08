import SwiftUI

/// Opens a book's detail screen by pushing it onto the enclosing navigation stack.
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
