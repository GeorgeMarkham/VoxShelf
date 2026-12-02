import SwiftUI

struct ContentView: View {
    @State private var selectedTab: ShelfTab = .home
    @State private var savedIDs: Set<String> = ["midnight-library", "ocean-at-end", "educated"]
    @State private var recentIDs: [String] = ["midnight-library", "educated", "ocean-at-end"]
    @State private var currentBookID = "midnight-library"
    @State private var isPlaying = true
    @State private var playbackSpeed = 1.0
    @State private var progress = 0.62
    @State private var showingPlayer = false
    @State private var searchText = ""

    private let books = Book.samples
    private var currentBook: Book { books.first(where: { $0.id == currentBookID }) ?? books[0] }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if selectedTab == .home {
                    NavigationStack {
                        HomeScreen(
                            books: books,
                            savedBooks: books.filter { savedIDs.contains($0.id) },
                            recentBooks: recentIDs.compactMap { id in books.first(where: { $0.id == id }) },
                            currentBook: currentBook,
                            progress: progress,
                            onPlay: startPlaying,
                            onSelect: selectBook,
                            onExplore: { selectedTab = .search }
                        )
                    }
                } else {
                    NavigationStack {
                        SearchScreen(
                            books: books,
                            searchText: $searchText,
                            savedIDs: savedIDs,
                            onToggleSaved: toggleSaved,
                            onSelect: selectBook
                        )
                    }
                }
            }
            if let book = books.first(where: { $0.id == currentBookID }) {
                MiniPlayer(book: book, isPlaying: isPlaying, progress: progress, onTap: { showingPlayer = true }, onPlayPause: { isPlaying.toggle() })
            }
            BottomTabs(selectedTab: $selectedTab)
        }
        .background(ShelfTheme.background.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showingPlayer) {
            PlayerScreen(book: currentBook, isPlaying: $isPlaying, speed: $playbackSpeed, progress: $progress, onClose: { showingPlayer = false })
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sensoryFeedback(.selection, trigger: selectedTab)
    }

    private func startPlaying(_ book: Book) {
        currentBookID = book.id
        isPlaying = true
        if !recentIDs.contains(book.id) { recentIDs.insert(book.id, at: 0) }
        showingPlayer = true
    }

    private func selectBook(_ book: Book) {
        currentBookID = book.id
        isPlaying = true
        if !recentIDs.contains(book.id) { recentIDs.insert(book.id, at: 0) }
    }

    private func toggleSaved(_ book: Book) {
        if savedIDs.contains(book.id) { savedIDs.remove(book.id) }
        else { savedIDs.insert(book.id) }
    }
}

private enum ShelfTab: String, CaseIterable {
    case home = "Home"
    case search = "Search"

    var symbol: String { self == .home ? "books.vertical.fill" : "magnifyingglass" }
}

private struct Book: Identifiable, Equatable {
    let id: String
    let title: String
    let author: String
    let narrator: String
    let duration: String
    let symbol: String
    let palette: Int
    let category: String

    static let samples: [Book] = [
        Book(id: "midnight-library", title: "The Midnight Library", author: "Matt Haig", narrator: "Carey Mulligan", duration: "8 hr 50 min", symbol: "moon.stars.fill", palette: 0, category: "Fiction"),
        Book(id: "ocean-at-end", title: "The Ocean at the End of the Lane", author: "Neil Gaiman", narrator: "Neil Gaiman", duration: "6 hr 24 min", symbol: "water.waves", palette: 1, category: "Fantasy"),
        Book(id: "educated", title: "Educated", author: "Tara Westover", narrator: "Julia Whelan", duration: "12 hr 10 min", symbol: "sunrise.fill", palette: 2, category: "Memoir"),
        Book(id: "project-hail", title: "Project Hail Mary", author: "Andy Weir", narrator: "Ray Porter", duration: "16 hr 10 min", symbol: "sparkles", palette: 3, category: "Sci-Fi"),
        Book(id: "circe", title: "Circe", author: "Madeline Miller", narrator: "Perdita Weeks", duration: "12 hr 8 min", symbol: "sailboat.fill", palette: 4, category: "Fantasy")
    ]
}

private enum ShelfTheme {
    static let background = Color(red: 0.055, green: 0.075, blue: 0.09)
    static let surface = Color(red: 0.105, green: 0.135, blue: 0.15)
    static let muted = Color(red: 0.61, green: 0.68, blue: 0.69)
    static let accent = Color(red: 0.96, green: 0.63, blue: 0.35)
    static let palettes: [[Color]] = [
        [Color(red: 0.89, green: 0.40, blue: 0.28), Color(red: 0.33, green: 0.16, blue: 0.35)],
        [Color(red: 0.22, green: 0.69, blue: 0.68), Color(red: 0.11, green: 0.29, blue: 0.42)],
        [Color(red: 0.91, green: 0.64, blue: 0.30), Color(red: 0.43, green: 0.27, blue: 0.20)],
        [Color(red: 0.51, green: 0.59, blue: 0.88), Color(red: 0.24, green: 0.28, blue: 0.53)],
        [Color(red: 0.78, green: 0.43, blue: 0.56), Color(red: 0.39, green: 0.23, blue: 0.43)]
    ]
}

private struct HomeScreen: View {
    let books: [Book]
    let savedBooks: [Book]
    let recentBooks: [Book]
    let currentBook: Book
    let progress: Double
    let onPlay: (Book) -> Void
    let onSelect: (Book) -> Void
    let onExplore: () -> Void

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 28) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("YOUR QUIET CORNER")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .tracking(2)
                            .foregroundStyle(ShelfTheme.accent)
                        Text("VoxShelf")
                            .font(.system(size: 32, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Image(systemName: "headphones")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(ShelfTheme.accent)
                        .frame(width: 48, height: 48)
                        .background(ShelfTheme.surface, in: Circle())
                }
                VStack(alignment: .leading, spacing: 15) {
                    SectionHeading(title: "PICK UP WHERE YOU LEFT OFF", trailing: "Now listening")
                    HStack(spacing: 16) {
                        BookArtwork(book: currentBook, width: 96, height: 126)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(currentBook.title)
                                .font(.system(size: 19, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(2)
                            Text(currentBook.author)
                                .font(.system(size: 14))
                                .foregroundStyle(ShelfTheme.muted)
                            ProgressView(value: progress)
                                .tint(ShelfTheme.accent)
                                .padding(.top, 4)
                            Text("\(Int(progress * 100))% listened")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(ShelfTheme.muted)
                            Button { onPlay(currentBook) } label: {
                                Label("Continue", systemImage: "play.fill")
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .foregroundStyle(ShelfTheme.background)
                                    .padding(.horizontal, 15)
                                    .padding(.vertical, 9)
                                    .background(ShelfTheme.accent, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(15)
                    .background(ShelfTheme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 15) {
                    SectionHeading(title: "YOUR BOOKSHELF", trailing: "\(savedBooks.count) books")
                    if savedBooks.isEmpty {
                        EmptyShelf(onExplore: onExplore)
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(alignment: .top, spacing: 15) {
                                ForEach(savedBooks) { book in
                                    Button { onSelect(book) } label: { BookShelfCard(book: book) }
                                        .buttonStyle(.plain)
                                }
                            }
                            .padding(.bottom, 2)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 15) {
                    SectionHeading(title: "RECENTLY PLAYED", trailing: "Your latest listens")
                    VStack(spacing: 8) {
                        ForEach(recentBooks) { book in
                            Button { onSelect(book) } label: { RecentBookRow(book: book, isCurrent: book.id == currentBook.id) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 20)
        }
        .background(ShelfTheme.background)
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct SearchScreen: View {
    let books: [Book]
    @Binding var searchText: String
    let savedIDs: Set<String>
    let onToggleSaved: (Book) -> Void
    let onSelect: (Book) -> Void

    private var results: [Book] {
        guard !searchText.isEmpty else { return books }
        return books.filter { $0.title.localizedCaseInsensitiveContains(searchText) || $0.author.localizedCaseInsensitiveContains(searchText) || $0.category.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("FIND YOUR NEXT LISTEN")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .tracking(2)
                        .foregroundStyle(ShelfTheme.accent)
                    Text("Explore")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
                HStack(spacing: 11) {
                    Image(systemName: "magnifyingglass").foregroundStyle(ShelfTheme.muted)
                    TextField("Title, author, or genre", text: $searchText)
                        .font(.system(size: 16))
                        .tint(ShelfTheme.accent)
                        .autocorrectionDisabled()
                }
                .padding(15)
                .background(ShelfTheme.surface, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                Text(searchText.isEmpty ? "AUDIOBOOKS FOR YOU" : "\(results.count) RESULTS")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.8)
                    .foregroundStyle(ShelfTheme.muted)
                if results.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                } else {
                    VStack(spacing: 12) {
                        ForEach(results) { book in
                            SearchBookRow(book: book, isSaved: savedIDs.contains(book.id), onSave: { onToggleSaved(book) }, onListen: { onSelect(book) })
                        }
                    }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 20)
        }
        .background(ShelfTheme.background)
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct PlayerScreen: View {
    let book: Book
    @Binding var isPlaying: Bool
    @Binding var speed: Double
    @Binding var progress: Double
    let onClose: () -> Void

    private let speeds: [Double] = [0.75, 1.0, 1.25, 1.5, 1.75, 2.0]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onClose) {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(ShelfTheme.surface, in: Circle())
                }
                Spacer()
                Text("NOW PLAYING")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(ShelfTheme.muted)
                Spacer()
                Image(systemName: "ellipsis")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(ShelfTheme.muted)
                    .frame(width: 44, height: 44)
            }
            .padding(.top, 12)
            Spacer(minLength: 24)
            BookArtwork(book: book, width: 260, height: 330)
                .shadow(color: ShelfTheme.palettes[book.palette].first.opacity(0.25), radius: 28, y: 16)
            VStack(spacing: 8) {
                Text(book.title)
                    .font(.system(size: 25, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white)
                Text("\(book.author)  ·  Narrated by \(book.narrator)")
                    .font(.system(size: 14))
                    .foregroundStyle(ShelfTheme.muted)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 28)
            VStack(spacing: 7) {
                Slider(value: $progress, in: 0...1)
                    .tint(ShelfTheme.accent)
                HStack {
                    Text("5:28:14")
                    Spacer()
                    Text("\(book.duration)")
                }
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(ShelfTheme.muted)
            }
            .padding(.top, 24)
            HStack(spacing: 30) {
                Button { progress = max(0, progress - 0.02) } label: {
                    Image(systemName: "gobackward.15").font(.system(size: 24, weight: .medium))
                }
                Button { isPlaying.toggle() } label: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 25, weight: .bold))
                        .foregroundStyle(ShelfTheme.background)
                        .frame(width: 72, height: 72)
                        .background(ShelfTheme.accent, in: Circle())
                }
                Button { progress = min(1, progress + 0.02) } label: {
                    Image(systemName: "goforward.15").font(.system(size: 24, weight: .medium))
                }
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white)
            .padding(.top, 16)
            HStack {
                Image(systemName: "moon.zzz")
                Spacer()
                Menu {
                    ForEach(speeds, id: \.self) { option in
                        Button {
                            speed = option
                        } label: {
                            if option == speed {
                                Label(String(format: "%.2g×", option), systemImage: "checkmark")
                            } else {
                                Text(String(format: "%.2g×", option))
                            }
                        }
                    }
                } label: {
                    Text(String(format: "%.2g×", speed))
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(ShelfTheme.accent)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 10)
                        .background(ShelfTheme.surface, in: Capsule())
                }
                Spacer()
                Image(systemName: "text.alignleft")
            }
            .font(.system(size: 16, weight: .medium))
            .foregroundStyle(ShelfTheme.muted)
            .padding(.top, 26)
            Spacer(minLength: 30)
        }
        .padding(.horizontal, 28)
        .background(LinearGradient(colors: [ShelfTheme.surface.opacity(0.72), ShelfTheme.background], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .sensoryFeedback(.selection, trigger: speed)
    }
}

private struct MiniPlayer: View {
    let book: Book
    let isPlaying: Bool
    let progress: Double
    let onTap: () -> Void
    let onPlayPause: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onTap) {
                HStack(spacing: 12) {
                    BookArtwork(book: book, width: 43, height: 48)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(book.title)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(book.author)
                            .font(.system(size: 11))
                            .foregroundStyle(ShelfTheme.muted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    Button(action: onPlayPause) {
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            GeometryReader { geometry in
                Capsule().fill(ShelfTheme.accent).frame(width: geometry.size.width * progress, height: 2)
            }
            .frame(height: 2)
        }
        .background(ShelfTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .padding(.horizontal, 12)
        .padding(.top, 7)
    }
}

private struct BottomTabs: View {
    @Binding var selectedTab: ShelfTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ShelfTab.allCases, id: \.self) { tab in
                Button { selectedTab = tab } label: {
                    VStack(spacing: 5) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 19, weight: .semibold))
                        Text(tab.rawValue)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(selectedTab == tab ? ShelfTheme.accent : ShelfTheme.muted)
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 30)
        .padding(.top, 4)
        .background(ShelfTheme.background)
    }
}

private struct BookArtwork: View {
    let book: Book
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack {
            LinearGradient(colors: ShelfTheme.palettes[book.palette], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle()
                .fill(.white.opacity(0.11))
                .frame(width: width * 0.75)
                .offset(x: width * 0.28, y: -height * 0.26)
            Image(systemName: book.symbol)
                .font(.system(size: width * 0.36, weight: .light))
                .foregroundStyle(.white.opacity(0.88))
                .shadow(color: .black.opacity(0.2), radius: 8, y: 3)
            VStack {
                Spacer()
                Text(book.title.uppercased())
                    .font(.system(size: max(8, width * 0.075), weight: .black, design: .serif))
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 7)
                    .padding(.bottom, 8)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(alignment: .leading) {
            Rectangle().fill(.white.opacity(0.16)).frame(width: 3).padding(.vertical, 5)
        }
    }
}

private struct BookShelfCard: View {
    let book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            BookArtwork(book: book, width: 126, height: 158)
            Text(book.title)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .lineLimit(1)
                .frame(width: 126, alignment: .leading)
            Text(book.author)
                .font(.system(size: 11))
                .foregroundStyle(ShelfTheme.muted)
                .lineLimit(1)
                .frame(width: 126, alignment: .leading)
        }
    }
}

private struct RecentBookRow: View {
    let book: Book
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: 12) {
            BookArtwork(book: book, width: 48, height: 58)
            VStack(alignment: .leading, spacing: 5) {
                Text(book.title).font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(.white).lineLimit(1)
                Text(book.author).font(.system(size: 12)).foregroundStyle(ShelfTheme.muted).lineLimit(1)
            }
            Spacer()
            if isCurrent {
                Image(systemName: "waveform")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(ShelfTheme.accent)
            } else {
                Image(systemName: "play.circle")
                    .font(.system(size: 25, weight: .light))
                    .foregroundStyle(ShelfTheme.muted)
            }
        }
        .padding(10)
        .background(ShelfTheme.surface.opacity(0.7), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .contentShape(Rectangle())
    }
}

private struct SearchBookRow: View {
    let book: Book
    let isSaved: Bool
    let onSave: () -> Void
    let onListen: () -> Void

    var body: some View {
        HStack(spacing: 13) {
            BookArtwork(book: book, width: 67, height: 83)
            VStack(alignment: .leading, spacing: 5) {
                Text(book.category.uppercased())
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(ShelfTheme.accent)
                Text(book.title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(book.author)
                    .font(.system(size: 12))
                    .foregroundStyle(ShelfTheme.muted)
                    .lineLimit(1)
                Text(book.duration)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(ShelfTheme.muted)
            }
            Spacer(minLength: 0)
            VStack(spacing: 4) {
                Button(action: onSave) {
                    Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(isSaved ? ShelfTheme.accent : ShelfTheme.muted)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                Button(action: onListen) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(ShelfTheme.background)
                        .frame(width: 34, height: 34)
                        .background(ShelfTheme.accent, in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(ShelfTheme.surface, in: RoundedRectangle(cornerRadius: 17, style: .continuous))
    }
}

private struct SectionHeading: View {
    let title: String
    let trailing: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .tracking(1.4)
                .foregroundStyle(.white.opacity(0.9))
            Spacer()
            Text(trailing)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(ShelfTheme.muted)
        }
    }
}

private struct EmptyShelf: View {
    let onExplore: () -> Void

    var body: some View {
        VStack(spacing: 11) {
            Image(systemName: "books.vertical")
                .font(.system(size: 27, weight: .light))
                .foregroundStyle(ShelfTheme.accent)
            Text("Your bookshelf is waiting")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Button("Explore audiobooks", action: onExplore)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(ShelfTheme.accent)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 25)
        .background(ShelfTheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

#Preview {
    ContentView()
}
範