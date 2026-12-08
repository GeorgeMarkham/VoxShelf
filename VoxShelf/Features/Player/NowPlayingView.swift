import SwiftUI
import AVKit
import MediaPlayer

private struct RoutePickerButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.activeTintColor = UIColor.tintColor
        view.tintColor = UIColor.label
        return view
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

private struct SystemVolumeSlider: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        MPVolumeView(frame: .zero)
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {}
}

struct NowPlayingView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(\.dismiss) private var dismiss
    @State private var isScrubbing = false
    @State private var scrubValue: Double = 0

    var body: some View {
        let player = env.player

        NavigationStack {
            ZStack {
                AppBackground()

                if let book = player.currentBook, let section = player.currentSection {
                    GeometryReader { geo in
                        let isCompact = geo.size.height < 640
                        let controlsBudget: CGFloat = isCompact ? 290 : 385
                        let maxWidth = max(geo.size.width - 56, 120)
                        let maxHeight = max(geo.size.height - controlsBudget, 90)
                        // Book aspect ratio is ~2:3, so width is constrained by both width and (height * 2/3)
                        let coverWidth = min(min(maxWidth, maxHeight * (2 / 3)), 230)

                        VStack(spacing: isCompact ? 10 : 18) {
                            Spacer(minLength: 4)

                            if coverWidth >= 70 {
                                BookCoverView(
                                    bookId: book.id,
                                    title: book.title,
                                    isThumbnail: false,
                                    cornerRadius: 6
                                )
                                .frame(width: coverWidth)
                                .shadow(color: .black.opacity(0.35), radius: 16, x: 0, y: 10)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(book.title)
                                    .font(.system(.title3, design: .serif, weight: .bold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.85)

                                Text(section.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Theme.accent)
                                    .lineLimit(2)

                                if !isCompact {
                                    Label(
                                        player.isPlayingOffline ? "Playing offline" : "Streaming",
                                        systemImage: player.isPlayingOffline ? "arrow.down.circle.fill" : "wifi"
                                    )
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 2)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            scrubber

                            transport

                            HStack(spacing: 14) {
                                SpeedButton()
                                Spacer(minLength: 0)
                                RoutePickerButton()
                                    .frame(width: 44, height: 44)
                                    .accessibilityLabel("Playback destination")
                                    .accessibilityIdentifier("now_playing_route_picker")
                            }

                            if !isCompact {
                                HStack(spacing: 10) {
                                    Image(systemName: "speaker.fill")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    SystemVolumeSlider()
                                        .frame(height: 36)
                                        .accessibilityLabel("Volume")
                                        .accessibilityIdentifier("now_playing_volume")
                                    Image(systemName: "speaker.wave.3.fill")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            Spacer(minLength: 4)
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .frame(maxWidth: 540)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else {
                    ContentUnavailableView("Nothing Playing", systemImage: "headphones")
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Label("Close", systemImage: "chevron.down")
                    }
                    .accessibilityIdentifier("now_playing_close")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDragIndicator(.visible)
        .alert(
            "Playback Problem",
            isPresented: Binding(
                get: { env.player.playbackError != nil },
                set: { if !$0 { env.player.playbackError = nil } }
            ),
            actions: { Button("OK", role: .cancel) {} },
            message: { Text(env.player.playbackError ?? "") }
        )
    }

    private var scrubber: some View {
        let player = env.player
        let upper = max(player.duration, 1)
        let current = isScrubbing ? scrubValue : min(player.elapsed, upper)
        let remaining = max(player.duration - current, 0)

        return VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { current },
                    set: { scrubValue = $0 }
                ),
                in: 0...upper,
                onEditingChanged: { editing in
                    if editing {
                        scrubValue = player.elapsed
                    } else {
                        player.seek(to: scrubValue)
                    }
                    isScrubbing = editing
                }
            )
            .tint(Theme.accent)
            .accessibilityIdentifier("now_playing_scrubber")
            .accessibilityLabel("Playback position")
            .accessibilityValue("\(Theme.formatTime(player.elapsed)) elapsed, \(Theme.formatTime(max(player.duration - player.elapsed, 0))) remaining")

            HStack {
                Text(Theme.formatTime(current))
                Spacer()
                Text("-" + Theme.formatTime(remaining))
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private var transport: some View {
        let player = env.player

        return HStack(spacing: 32) {
            Button {
                player.skip(by: -15)
            } label: {
                Image(systemName: "gobackward.15")
                    .font(.title2.weight(.medium))
                    .frame(width: 56, height: 56)
            }
            .keyboardShortcut("[", modifiers: .command)
            .accessibilityLabel("Rewind 15 seconds")
            .accessibilityIdentifier("skip_backward_button")

            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 72))
                    .foregroundStyle(Theme.accentGradient)
                    .frame(width: 80, height: 80)
                    .contentTransition(.symbolEffect(.replace))
            }
            .keyboardShortcut(.space, modifiers: [])
            .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
            .accessibilityIdentifier("now_playing_play_pause")
            .sensoryFeedback(.impact, trigger: player.isPlaying)

            Button {
                player.skip(by: 15)
            } label: {
                Image(systemName: "goforward.15")
                    .font(.title2.weight(.medium))
                    .frame(width: 56, height: 56)
            }
            .keyboardShortcut("]", modifiers: .command)
            .accessibilityLabel("Forward 15 seconds")
            .accessibilityIdentifier("skip_forward_button")
        }
        .foregroundStyle(.primary)
    }
}

private struct SpeedButton: View {
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        Menu {
            ForEach(AudiobookPlayerService.speedOptions, id: \.self) { option in
                Button {
                    env.player.setRate(option)
                } label: {
                    if env.player.rate == option {
                        Label(Theme.formatSpeed(option), systemImage: "checkmark")
                    } else {
                        Text(Theme.formatSpeed(option))
                    }
                }
            }
        } label: {
            Label("Speed \(Theme.formatSpeed(env.player.rate))", systemImage: "speedometer")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .background(.regularMaterial, in: Capsule())
        }
        .sensoryFeedback(.selection, trigger: env.player.rate)
        .accessibilityIdentifier("playback_speed_button")
        .accessibilityLabel("Playback speed")
        .accessibilityValue(Theme.formatSpeed(env.player.rate))
    }
}
