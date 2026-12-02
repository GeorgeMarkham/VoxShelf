import SwiftUI

struct MiniPlayerView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        if let book = env.player.currentBook, let section = env.player.currentSection {
            HStack(spacing: 12) {
                Button {
                    env.isNowPlayingPresented = true
                } label: {
                    HStack(spacing: 12) {
                        BookCoverView(bookId: book.id, title: "", width: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(book.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text(section.title)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Now playing: \(book.title), \(section.title)")
                .accessibilityHint("Opens the player")

                if sizeClass == .regular {
                    Button {
                        env.player.skip(by: -15)
                    } label: {
                        Image(systemName: "gobackward.15").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Rewind 15 seconds")
                }

                Button {
                    env.player.togglePlayPause()
                } label: {
                    Image(systemName: env.player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .frame(width: 44, height: 44)
                        .contentTransition(.symbolEffect(.replace))
                }
                .accessibilityLabel(env.player.isPlaying ? "Pause" : "Play")
                .accessibilityIdentifier("mini_player_play_pause")
                .sensoryFeedback(.impact, trigger: env.player.isPlaying)

                if sizeClass == .regular {
                    Button {
                        env.player.skip(by: 15)
                    } label: {
                        Image(systemName: "goforward.15").frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Forward 15 seconds")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
            .padding(.horizontal, 12)
            .padding(.bottom, 4)
            .frame(maxWidth: 640)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityIdentifier("mini_player_bar")
        }
    }
}
