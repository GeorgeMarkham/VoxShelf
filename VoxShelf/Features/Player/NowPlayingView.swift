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
        let view = MPVolumeView(frame: .zero)
        view.showsRouteButton = false
        return view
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
                        let compactSpacing = min(max(geo.size.height * 0.018, 6), 12)
                        let isCompact: Bool = geo.size.height < 600
                        let controlsHeight: CGFloat = isCompact ? 300 : 390
                        let widthLimit: CGFloat = geo.size.width - 48
                        let heightLimit: CGFloat = geo.size.height - controlsHeight
                        let coverWidth: CGFloat = min(min(widthLimit, heightLimit), 240)
                        VStack(spacing: compactSpacing) {
                            if coverWidth >= 80 {
                                BookCoverView(bookId: book.id, title: book.title, width: coverWidth)
                                    .padding(.top, 4)
                            }
                            VStack(spacing: 5) {
                                Text(book.title)
                                    .font(.system(.title2, design: .serif, weight: .bold))
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.8)
                                Text(section.title)
                                    .font(.headline)
                                    .foregroundStyle(Theme.accent)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                                if !isCompact {
                                    Label(
                                        player.isPlayingOffline ? "Playing offline" : "Streaming",
                                        systemImage: player.isPlayingOffline ? "arrow.down.circle.fill" : "wifi"
                                    )
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                            }
                            Spacer(minLength: 0)
                            scrubber
                            transport
                            HStack(spacing: 16) {
                                SpeedButton()
                                RoutePickerButton()
                                    .frame(width: 44, height: 44)
                                    .accessibilityLabel("Playback destination")
                                    .accessibilityIdentifier("now_playing_route_picker")
                            }
                            if !isCompact {
                                HStack(spacing: 10) {
                                    Image(systemName: "speaker.fill").foregroundStyle(.secondary)
                                    SystemVolumeSlider()
                                        .frame(height: 44)
                                        .accessibilityLabel("Volume")
                                        .accessibilityIdentifier("now_playing_volume")
                                    Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .frame(maxWidth: 560)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else {
                    ContentUnavailableView("Nothing Playing", systemImage: "headphones")
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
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
        let upper: Double = max(player.duration, 1)
        return VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { isScrubbing ? scrubValue : min(player.elapsed, upper) },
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
            .accessibilityIdentifier("now_playing_scrubber")
            .accessibilityLabel("Playback position")
            .accessibilityValue("\(Theme.formatTime(player.elapsed)) elapsed, \(Theme.formatTime(max(player.duration - player.elapsed, 0))) remaining")
            HStack {
                Text(Theme.formatTime(isScrubbing ? scrubValue : player.elapsed))
                Spacer()
                Text("-" + Theme.formatTime(max(player.duration - (isScrubbing ? scrubValue : player.elapsed), 0)))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private var transport: some View {
        let player = env.player
        return HStack(spacing: 28) {
            Button { player.skip(by: -15) } label: {
                Image(systemName: "gobackward.15").font(.title).frame(width: 56, height: 56)
            }
            .keyboardShortcut("[", modifiers: .command)
            .accessibilityLabel("Rewind 15 seconds")
            .accessibilityIdentifier("skip_backward_button")

            Button { player.togglePlayPause() } label: {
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

            Button { player.skip(by: 15) } label: {
                Image(systemName: "goforward.15").font(.title).frame(width: 56, height: 56)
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
                .font(.headline)
                .padding(.horizontal, 20)
                .frame(minHeight: 44)
                .background(.regularMaterial, in: Capsule())
        }
        .sensoryFeedback(.selection, trigger: env.player.rate)
        .accessibilityIdentifier("playback_speed_button")
        .accessibilityLabel("Playback speed")
        .accessibilityValue(Theme.formatSpeed(env.player.rate))
    }
}
