import SwiftUI

enum Theme {
    static let accent = Color(red: 0.93, green: 0.55, blue: 0.20)
    static let accentDeep = Color(red: 0.78, green: 0.36, blue: 0.16)
    static let wood = Color(red: 0.42, green: 0.27, blue: 0.17)
    static let woodDark = Color(red: 0.28, green: 0.17, blue: 0.11)

    static let accentGradient = LinearGradient(
        colors: [accent, accentDeep],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let shelfGradient = LinearGradient(
        colors: [wood, woodDark],
        startPoint: .top,
        endPoint: .bottom
    )

    private static let coverPalettes: [[Color]] = [
        [Color(red: 0.85, green: 0.45, blue: 0.20), Color(red: 0.60, green: 0.25, blue: 0.15)],
        [Color(red: 0.25, green: 0.50, blue: 0.55), Color(red: 0.12, green: 0.30, blue: 0.40)],
        [Color(red: 0.55, green: 0.35, blue: 0.60), Color(red: 0.30, green: 0.20, blue: 0.45)],
        [Color(red: 0.35, green: 0.55, blue: 0.35), Color(red: 0.18, green: 0.35, blue: 0.25)],
        [Color(red: 0.75, green: 0.30, blue: 0.35), Color(red: 0.45, green: 0.15, blue: 0.25)],
        [Color(red: 0.80, green: 0.62, blue: 0.25), Color(red: 0.55, green: 0.38, blue: 0.15)]
    ]

    static func coverColors(for id: String) -> [Color] {
        var hash = 5381
        for scalar in id.unicodeScalars {
            hash = (hash &* 33 &+ Int(scalar.value)) & 0xFFFFFF
        }
        return coverPalettes[hash % coverPalettes.count]
    }

    static func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(min(seconds, 359_999))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }

    static func formatSpeed(_ rate: Float) -> String {
        let text: String = rate == rate.rounded() ? String(format: "%.1f", rate) : String(format: "%g", rate)
        return text + "x"
    }
}

struct AppBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        LinearGradient(
            colors: scheme == .dark
                ? [Color(red: 0.14, green: 0.10, blue: 0.08), Color(red: 0.07, green: 0.06, blue: 0.06)]
                : [Color(red: 1.0, green: 0.96, blue: 0.90), Color(red: 0.98, green: 0.90, blue: 0.82)],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

struct BookCoverView: View {
    let bookId: String
    let title: String
    var width: CGFloat = 110

    private var placeholder: some View {
        let colors: [Color] = Theme.coverColors(for: bookId)
        return ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: "waveform")
                .font(.system(size: width * 0.5, weight: .bold))
                .foregroundStyle(.white.opacity(0.14))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(title)
                .font(.system(size: max(width * 0.1, 10), weight: .bold, design: .serif))
                .foregroundStyle(.white)
                .lineLimit(4)
                .multilineTextAlignment(.leading)
                .padding(8)
        }
    }

    var body: some View {
        let url: URL? = CoverCache.shared.url(for: bookId, preferFull: width >= 100)
        Group {
            if let url {
                AsyncImage(url: url, transaction: Transaction(animation: .easeIn(duration: 0.2))) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: width, height: width * 1.45)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(alignment: .leading) {
            Rectangle().fill(.black.opacity(0.18)).frame(width: 3)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .shadow(color: .black.opacity(0.3), radius: 4, x: 2, y: 3)
        .accessibilityHidden(true)
    }
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

extension View {
    func card() -> some View { modifier(CardBackground()) }
}
