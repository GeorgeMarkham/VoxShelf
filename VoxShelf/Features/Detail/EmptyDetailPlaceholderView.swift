import SwiftUI

struct EmptyDetailPlaceholderView: View {
    var body: some View {
        ContentUnavailableView(
            "Choose an Audiobook",
            systemImage: "headphones",
            description: Text("Choose an audiobook to view chapters and listen.")
        )
        .accessibilityIdentifier("empty_detail_placeholder")
    }
}
