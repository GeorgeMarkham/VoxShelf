import SwiftUI

struct MiniPlayerView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var barShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
    }

    var body: some View {
        if let book = env.player.currentBook, let section = env.player.currentSection {
            HStack(spacing: 12) {
                Button {
                    env.isNowPlayingPresented = true
                } label: {
                    HStack(spacing: 12) {
                        BookCoverView(
                            bookId: book.id,
                            title: "",
                            isThumbnail: true,
                            cornerRadius: 3
                        )
                        .frame(width: 34, height: 50)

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

                        Spacer(minLength: 4)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Now playing: \(book.title), \(section.title)")
                .accessibilityHint("Opens the player")

                HStack(spacing: 4) {
                    if sizeClass == .regular {
                        Button {
                            env.player.skip(by: -15)
                        } label: {
                            Image(systemName: "gobackward.15")
                                .font(.body.weight(.medium))
                                .frame(width: 40, height: 40)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Rewind 15 seconds")
                    }

                    Button {
                        env.player.togglePlayPause()
                    } label: {
                        Image(systemName: env.player.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3.weight(.semibold))
                            .frame(width: 40, height: 40)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(env.player.isPlaying ? "Pause" : "Play")
                    .accessibilityIdentifier("mini_player_play_pause")
                    .sensoryFeedback(.impact, trigger: env.player.isPlaying)

                    Button {
                        env.player.skip(by: 15)
                    } label: {
                        Image(systemName: "goforward.15")
                            .font(.body.weight(.medium))
                            .frame(width: 40, height: 40)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Forward 15 seconds")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .glassEffect(.regular, in: barShape)
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
            .transition(
                .move(edge: .bottom)
                .combined(with: .opacity)
                .animation(.bouncy)
            )
            .accessibilityIdentifier("mini_player_bar")
        }
    }
}
