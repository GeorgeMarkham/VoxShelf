import SwiftUI
import UIKit

enum Theme {
    static var selected: ReadingTheme {
        let id = UserDefaults.standard.string(forKey: "selectedReadingTheme") ?? "velaris"
        return ReadingTheme.all.first(where: { $0.id == id })
            ?? ReadingTheme.custom.first(where: { $0.id == id })
            ?? ReadingTheme.all[0]
    }

    static var accent: Color { Color(hex: selected.accent) }
    static var accentDeep: Color { Color(hex: selected.accent).opacity(0.72) }
    static var wood: Color { Color(hex: selected.card) }
    static var woodDark: Color { Color(hex: selected.background) }
    static var surface: Color { Color(hex: selected.card) }
    static var foreground: Color { Color(hex: selected.text) }
    static var headingFont: Font { title(.title3, .bold) }

    static func font(_ name: String, _ style: Font.TextStyle, _ weight: Font.Weight) -> Font {
        switch name {
        case "Serif": return .system(style, design: .serif, weight: weight)
        case "Rounded": return .system(style, design: .rounded, weight: weight)
        case "Condensed": return Font.system(style, design: .default, weight: weight).width(.condensed)
        default: return .system(style, design: .default, weight: weight)
        }
    }

    /// Titles and headings.
    static func title(_ style: Font.TextStyle, _ weight: Font.Weight = .bold) -> Font {
        font(selected.font, style, weight)
    }

    /// Timestamps, metadata, controls and pills.
    static func meta(_ style: Font.TextStyle, _ weight: Font.Weight = .regular) -> Font {
        font(selected.secondaryFont, style, weight)
    }

    static var secondaryText: Color { Color(hex: selected.text).opacity(0.7) }

    static var accentGradient: LinearGradient {
        LinearGradient(
            colors: [accent, accentDeep],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var shelfGradient: LinearGradient {
        LinearGradient(
            colors: [wood, woodDark],
            startPoint: .top,
            endPoint: .bottom
        )
    }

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
    @AppStorage("selectedReadingTheme") private var selectedTheme = "velaris"
    @AppStorage("customReadingThemes") private var customThemeData = Data()

    var body: some View {
        let _ = selectedTheme
        let _ = customThemeData
        let current: ReadingTheme = Theme.selected
        LinearGradient(
            colors: [Color(hex: current.background), Color(hex: current.background).opacity(0.94)],
            startPoint: .top,
            endPoint: .bottom
        )
        .overlay {
            ThemeDecoration(theme: current)
                .allowsHitTesting(false)
        }
        .ignoresSafeArea()
    }
}

private struct MotifSpec {
    var symbols: [String]
    var count: Int
    var minSize: CGFloat
    var maxSize: CGFloat
    var opacity: Double
    var rotates: Bool
}

private func motifSpec(_ motif: String) -> MotifSpec? {
    switch motif {
    case "stars": return MotifSpec(symbols: ["star.fill", "sparkle", "circle.fill", "star.fill"], count: 90, minSize: 3, maxSize: 13, opacity: 0.3, rotates: true)
    case "hearts": return MotifSpec(symbols: ["heart.fill", "sparkle"], count: 26, minSize: 6, maxSize: 15, opacity: 0.2, rotates: true)
    case "magnifier": return MotifSpec(symbols: ["magnifyingglass"], count: 14, minSize: 10, maxSize: 22, opacity: 0.14, rotates: true)
    case "books": return MotifSpec(symbols: ["book.closed.fill", "bookmark.fill", "pencil"], count: 16, minSize: 9, maxSize: 18, opacity: 0.13, rotates: true)
    case "rain": return MotifSpec(symbols: ["drop.fill"], count: 40, minSize: 4, maxSize: 9, opacity: 0.18, rotates: false)
    case "fog": return MotifSpec(symbols: ["cloud.fill", "moon.fill", "cloud.fill"], count: 8, minSize: 36, maxSize: 90, opacity: 0.09, rotates: false)
    case "waves": return MotifSpec(symbols: ["water.waves", "sun.max.fill", "sparkle"], count: 18, minSize: 8, maxSize: 18, opacity: 0.16, rotates: false)
    case "desire": return MotifSpec(symbols: ["sparkle", "drop.fill", "sparkle"], count: 18, minSize: 5, maxSize: 12, opacity: 0.3, rotates: true)
    case "dots": return MotifSpec(symbols: ["circle.fill"], count: 90, minSize: 3, maxSize: 8, opacity: 0.15, rotates: false)
    case "sun": return MotifSpec(symbols: ["sun.max.fill", "sparkle", "circle.fill"], count: 20, minSize: 6, maxSize: 14, opacity: 0.15, rotates: true)
    case "leaves": return MotifSpec(symbols: ["leaf.fill", "leaf", "leaf.fill", "camera.macro"], count: 90, minSize: 6, maxSize: 14, opacity: 0.26, rotates: true)
    default: return nil
    }
}

private func unitRandom(_ index: Int, _ salt: Int) -> CGFloat {
    var h: UInt64 = UInt64(index + 1) &* 7919 &+ UInt64(salt + 1) &* 104729
    h = h &* 6364136223846793005 &+ 1442695040888963407
    h = h ^ (h >> 29)
    h = h &* 6364136223846793005 &+ 1442695040888963407
    return CGFloat((h >> 33) % 10000) / 10000
}

struct MotifCanvas: View {
    let motif: String
    let main: Color
    let accent: Color

    private var fades: Bool { motif != "stars" }

    var body: some View {
        content
            .mask {
                LinearGradient(
                    colors: [Color.white, Color.white.opacity(fades ? 0.7 : 1)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
    }

    @ViewBuilder private var content: some View {
        if motif == "corkboard" {
            CorkboardCanvas(main: main)
        } else if motif == "vignette" {
            VignetteBackdrop(main: main)
        } else if motif == "desire" {
            ZStack {
                DesireGlow(accent: accent)
                symbolCanvas
            }
        } else {
            symbolCanvas
        }
    }

    @ViewBuilder private var symbolCanvas: some View {
        if let spec = motifSpec(motif) {
            Canvas { context, size in
                for index in 0..<spec.count {
                    let name: String = spec.symbols[index % spec.symbols.count]
                    var resolved = context.resolve(Image(systemName: name))
                    resolved.shading = .color(index % 4 == 1 ? accent : main)
                    let x: CGFloat = unitRandom(index, 1) * size.width
                    let y: CGFloat = unitRandom(index, 2) * size.height
                    let big: CGFloat = unitRandom(index, 3)
                    let s: CGFloat = spec.minSize + (spec.maxSize - spec.minSize) * big * big
                    let alpha: Double = spec.opacity * (0.45 + 0.55 * Double(unitRandom(index, 4)))
                    let angle: Double = spec.rotates ? Double(unitRandom(index, 5)) * 0.9 - 0.45 : 0
                    let k: CGFloat = s / max(resolved.size.width, resolved.size.height, 1)
                    var c = context
                    c.opacity = alpha
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .radians(angle))
                    c.scaleBy(x: k, y: k)
                    c.draw(resolved, at: .zero, anchor: .center)
                }
            }
        } else {
            Color.clear
        }
    }
}

private struct CorkboardCanvas: View {
    let main: Color

    var body: some View {
        Canvas { context, size in
            var grid = Path()
            let step: CGFloat = 32
            var x: CGFloat = 0
            while x <= size.width {
                grid.move(to: CGPoint(x: x, y: 0))
                grid.addLine(to: CGPoint(x: x, y: size.height))
                x += step
            }
            var y: CGFloat = 0
            while y <= size.height {
                grid.move(to: CGPoint(x: 0, y: y))
                grid.addLine(to: CGPoint(x: size.width, y: y))
                y += step
            }
            context.stroke(grid, with: .color(main.opacity(0.13)), lineWidth: 0.6)
            for index in 0..<70 {
                let px: CGFloat = unitRandom(index, 11) * size.width
                let py: CGFloat = unitRandom(index, 12) * size.height
                let d: CGFloat = 2 + 2 * unitRandom(index, 13)
                let rect = CGRect(x: px - d / 2, y: py - d / 2, width: d, height: d)
                context.fill(Path(ellipseIn: rect), with: .color(main.opacity(0.22)))
            }
        }
    }
}

private struct VignetteBackdrop: View {
    let main: Color

    var body: some View {
        ZStack {
            Canvas { context, size in
                for index in 0..<220 {
                    let px: CGFloat = unitRandom(index, 21) * size.width
                    let py: CGFloat = unitRandom(index, 22) * size.height
                    let rect = CGRect(x: px, y: py, width: 1.2, height: 1.2)
                    context.fill(Path(ellipseIn: rect), with: .color(main.opacity(0.16)))
                }
            }
            RadialGradient(
                colors: [Color.clear, Color.black.opacity(0.4)],
                center: .center,
                startRadius: 180,
                endRadius: 560
            )
        }
    }
}

private struct DesireGlow: View {
    let accent: Color

    var body: some View {
        ZStack {
            RadialGradient(
                colors: [Color.clear, accent.opacity(0.28)],
                center: .center,
                startRadius: 160,
                endRadius: 560
            )
            LinearGradient(
                colors: [Color.clear, accent.opacity(0.3)],
                startPoint: .center,
                endPoint: .bottom
            )
        }
    }
}

private struct ThemeDecoration: View {
    let theme: ReadingTheme

    var body: some View {
        MotifCanvas(motif: theme.effectiveMotif, main: Color(hex: theme.text), accent: Color(hex: theme.accent))
    }
}

extension Color {
    var hexString: String {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        let ri = Int((min(max(r, 0), 1) * 255).rounded())
        let gi = Int((min(max(g, 0), 1) * 255).rounded())
        let bi = Int((min(max(b, 0), 1) * 255).rounded())
        return String(format: "%02X%02X%02X", ri, gi, bi)
    }

    init(hex: String) {
        let value = UInt64(hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted), radix: 16) ?? 0
        self.init(.sRGB, red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255, opacity: 1)
    }
}

struct ReadingTheme: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var category: String
    var mood: String
    var background: String
    var card: String
    var text: String
    var accent: String
    var font: String
    var detailFont: String? = nil
    var motif: String? = nil

    private static let defaultMotifs: [String: String] = [
        "velaris": "stars", "court": "stars", "cottage": "leaves", "casefile": "corkboard",
        "academia": "vignette", "maincharacter": "hearts", "coastal": "waves", "bronze": "vignette",
        "orbital": "stars", "highlight": "vignette", "touch": "desire", "credits": "fog",
        "murder": "magnifier", "rain": "vignette", "sadgirl": "vignette", "annotated": "vignette",
        "roadtrip": "stars", "panel": "dots", "notes": "stars", "tbr": "books"
    ]

    /// Background decoration style.
    var effectiveMotif: String { motif ?? Self.defaultMotifs[id] ?? "none" }

    private static let defaultDetailFonts: [String: String] = [
        "cottage": "Sans", "casefile": "Condensed", "orbital": "Rounded",
        "murder": "Rounded", "annotated": "Rounded", "panel": "Rounded"
    ]

    /// Font for timestamps, metadata, and controls.
    var secondaryFont: String { detailFont ?? Self.defaultDetailFonts[id] ?? "Sans" }

    static let all: [ReadingTheme] = [
        .init(id: "velaris", name: "Velaris After Dark", category: "Romantasy", mood: "Morally grey MMCs, shadow daddies, and 2am chapter cliffhangers.", background: "17111F", card: "3C3046", text: "E9E1EB", accent: "D99A9E", font: "Serif"),
        .init(id: "court", name: "High Court & Hearthstone", category: "Epic Fantasy", mood: "Map-flipping, found-family politics, and tea-stained lore.", background: "171716", card: "424443", text: "F1E6CD", accent: "C58B43", font: "Serif"),
        .init(id: "cottage", name: "Cozy Cottagecore Guild", category: "Cozy Fantasy", mood: "Zero stakes, maximum found family, baking potions in a rainstorm.", background: "26352B", card: "514F3D", text: "F2E9D4", accent: "D8AA50", font: "Rounded"),
        .init(id: "casefile", name: "Case File 04:00 AM", category: "Crime & Thriller", mood: "Unreliable narrators, red-string corkboards, and one-more-chapter panic.", background: "17191B", card: "414346", text: "F0F0ED", accent: "D8414B", font: "Sans"),
        .init(id: "academia", name: "Detention in the Stacks", category: "Dark Academia", mood: "Secret societies, Latin footnotes, and freezing stone libraries.", background: "211913", card: "493528", text: "EFE6D6", accent: "B89454", font: "Serif"),
        .init(id: "maincharacter", name: "Main Character Energy", category: "Rom-Com & Contemporary", mood: "Banter, fake dating, iced lattes, and swinging your kicks on the commute.", background: "321E2B", card: "60414F", text: "F8E8E2", accent: "F28D79", font: "Rounded"),
        .init(id: "coastal", name: "Coastal Paperback", category: "Beach Read / Summer Fiction", mood: "Sunburnt shoulders, messy group chats, and salt-air nostalgia.", background: "172A36", card: "34545A", text: "E3F0E8", accent: "D47758", font: "Rounded"),
        .init(id: "bronze", name: "Bronze Age Dispatch", category: "Mythology & Historical Fiction", mood: "Hubris, gods meddling in group chats, and chariot-dust epics.", background: "482D20", card: "64432B", text: "F4E4C5", accent: "D18C32", font: "Serif"),
        .init(id: "orbital", name: "Orbital Commute", category: "Sci-Fi & Speculative", mood: "Cryo-sleep narrators, neon airlocks, and 2x-speed starships.", background: "0B1018", card: "303A45", text: "DDF8FA", accent: "9A72F2", font: "Sans"),
        .init(id: "highlight", name: "Highlight & Underline", category: "Non-Fiction & Essays", mood: "Dog-eared margins, productivity spirals, and “wait, rewind 30 seconds.”", background: "252729", card: "4B4D4A", text: "F3F1E9", accent: "D9DC46", font: "Sans"),
        .init(id: "touch", name: "Touch Her & Die", category: "Dark Romance", mood: "Obsessive anti-heroes, morally bankrupt plots, and checking if anyone is reading over your shoulder.", background: "0A0407", card: "3D0F1C", text: "F1E1DD", accent: "E0365B", font: "Serif"),
        .init(id: "credits", name: "After the Credits", category: "Horror & Gothic", mood: "Creaking floorboards, fog-soaked manors, and instantly turning the hallway light back on.", background: "171A1B", card: "394144", text: "E8ECE9", accent: "9AAE76", font: "Serif"),
        .init(id: "murder", name: "Murder in the Drawing Room", category: "Cozy Mystery", mood: "Poisoned tea, nosy villagers, and solving the twist twenty minutes before the narrator.", background: "1E3026", card: "514636", text: "F0E6D4", accent: "C3A044", font: "Serif"),
        .init(id: "rain", name: "Yearning in the Rain", category: "Regency & Period Drama", mood: "Hand-flexing tension, candlelit ballrooms, and letters folded three times.", background: "152D32", card: "3C505B", text: "E7ECE9", accent: "D5B982", font: "Serif"),
        .init(id: "sadgirl", name: "Sad Girl Autumn", category: "Literary Fiction", mood: "Unlikable protagonists, rainy bus windows, and staring at the ceiling after the last sentence.", background: "292829", card: "514944", text: "E5E1DF", accent: "B66A4B", font: "Serif"),
        .init(id: "annotated", name: "Annotated Paperback", category: "Light Academia", mood: "Afternoon library sunbeams, iced Earl Grey, and underlining sentences that hurt your feelings.", background: "34251D", card: "66503D", text: "F4EAD8", accent: "8FA17A", font: "Serif"),
        .init(id: "roadtrip", name: "Found Family Roadtrip", category: "YA & Coming-of-Age", mood: "Late-night diners, mixtape chapters, and bittersweet endings that ruin your weekend.", background: "202642", card: "414B68", text: "E8EDF6", accent: "E0B54B", font: "Rounded"),
        .init(id: "panel", name: "Panel by Panel", category: "Manga & Graphic Novels", mood: "Late-night bingeing, dramatic plot twists, and zero plans to go to sleep.", background: "121214", card: "414144", text: "F5F2F0", accent: "EF628D", font: "Sans"),
        .init(id: "notes", name: "2 AM Notes App", category: "Poetry & Memoirs", mood: "Quiet honesty, voice-note intimacy, and hitting the back-15 button to hear that line again.", background: "242229", card: "44414C", text: "F0EAE4", accent: "BBA5D8", font: "Serif"),
        .init(id: "tbr", name: "TBR Pile Denier", category: "Book Club & General Mood Reader", mood: "Buying three new audiobooks while ignoring the twelve already on your shelf.", background: "3A2924", card: "65443B", text: "F5E9C9", accent: "809BB3", font: "Rounded")
    ]

    static var custom: [ReadingTheme] {
        guard let data = UserDefaults.standard.data(forKey: "customReadingThemes"),
              let themes = try? JSONDecoder().decode([ReadingTheme].self, from: data) else { return [] }
        return themes
    }
}

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(Theme.surface.opacity(0.9), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

extension View {
    func card() -> some View { modifier(CardBackground()) }
}
