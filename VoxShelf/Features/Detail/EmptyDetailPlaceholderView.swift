import SwiftUI

struct EmptyDetailPlaceholderView: View {
    var body: some View {
        ContentUnavailableView(
            "Select a Book",
            systemImage: "books.vertical",
            description: Text("Choose an audiobook to see its chapters and start listening.")
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppBackground())
    }
}
