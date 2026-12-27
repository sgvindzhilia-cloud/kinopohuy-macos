import Kingfisher
import SwiftUI

/// The phone's look: the system's type, glass and controls; the greys are the Mac app's.
enum KP {
    static let bg = Color(red: 29 / 255, green: 29 / 255, blue: 29 / 255) // #1D1D1D
    static let surface = Color(red: 46 / 255, green: 46 / 255, blue: 46 / 255) // #2E2E2E
    static let ink = bg
    static let gutter: CGFloat = 20
    static let posterRadius: CGFloat = 12
    static let groupRadius: CGFloat = 26

    static func ratingText(_ value: Float) -> String {
        String(format: "%.1f", value)
    }
}

extension Image {
    /// A Hugeicons icon by the name of the SF Symbol it stands for.
    init(hi name: String) {
        self.init("hi.\(name)")
    }
}

extension ImageResource {
    static func hi(_ name: String) -> ImageResource {
        ImageResource(name: "hi.\(name)", bundle: .main)
    }
}

extension View {
    /// A tab's or page's ground, darkening towards the bottom so the tab bar's glass reads over posters.
    func kpPage(fade: Bool = true) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(KP.bg.ignoresSafeArea())
            .overlay(alignment: .bottom) {
                if fade {
                    LinearGradient(
                        stops: [
                            .init(color: KP.bg.opacity(0), location: 0),
                            .init(color: KP.bg.opacity(0.72), location: 0.45),
                            .init(color: KP.bg.opacity(0.96), location: 0.82),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: 190)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                }
            }
    }
}

/// A picture from the site, filling its frame; grey until it's in.
struct Picture: View {
    let url: String?
    /// The size it's drawn at, in points: decoded at 3×, not at the file's own size.
    var size: CGSize?
    var clear = false

    var body: some View {
        KFImage(URL(string: url ?? ""))
            .setProcessor(size.map { DownsamplingImageProcessor(size: CGSize(width: $0.width * 3, height: $0.height * 3)) } ?? DefaultImageProcessor.default)
            .placeholder { clear ? Color.clear : KP.surface }
            .resizable()
            .fade(duration: 0.25)
            .cancelOnDisappear(true)
            .scaledToFill()
    }
}

/// A poster (2:3) with the name and one line on its darkened foot.
struct PosterCard: View {
    var title: String?
    var subtitle: String?
    var poster: String?
    var rank: Int?
    var progress: Double?
    /// nil: as wide as it's given (a grid's column).
    var width: CGFloat?

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: KP.posterRadius, style: .continuous) }

    var body: some View {
        Color.clear
            .aspectRatio(2 / 3, contentMode: .fit)
            .frame(width: width)
            .overlay { Picture(url: poster, size: CGSize(width: 140, height: 210)) }
            .overlay {
                // Dark enough at the foot to cover the name printed on the poster itself.
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.38),
                        .init(color: .black.opacity(0.55), location: 0.63),
                        .init(color: .black.opacity(0.88), location: 0.845),
                        .init(color: .black.opacity(0.94), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            }
            .overlay(alignment: .bottom) { caption }
            .overlay(alignment: .topLeading) {
                if let rank {
                    Text(verbatim: "\(rank)")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.leading, 9)
                        .padding(.top, 3)
                }
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(.white.opacity(0.16), lineWidth: 1) }
            .contentShape(shape)
    }

    private var caption: some View {
        VStack(spacing: 2) {
            if let title {
                Text(verbatim: title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
            if let subtitle {
                Text(verbatim: subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
            }
            if let progress {
                ProgressLine(value: progress).padding(.top, 5)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 7)
        .padding(.bottom, 9)
    }
}

struct ProgressLine: View {
    let value: Double

    var body: some View {
        Capsule()
            .fill(.white.opacity(0.25))
            .frame(height: 3)
            .overlay {
                GeometryReader { proxy in
                    Capsule().fill(.white).frame(width: max(3, proxy.size.width * min(1, max(0, value))))
                }
            }
    }
}

/// A title from the site's lists: its poster, opening its page; held, what to do with it.
struct MovieCard: View {
    let movie: MovieSimple
    var rank: Int?
    var width: CGFloat?
    var onOpen: () -> Void = {}

    @Environment(\.push) private var push
    @Environment(\.kpWatchHistory) private var history

    /// For a film only: a series' row in the history may be long behind where you are.
    private var progress: Double? {
        guard let entry = history[movie.movieId.id], entry.season.isEmpty, entry.episode.isEmpty else { return nil }
        return entry.fraction
    }

    /// «2026, США, Драмы» as «2026 · США».
    private var subtitle: String? {
        guard let details = movie.details else { return nil }
        let parts = details.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        return parts.prefix(2).joined(separator: " · ")
    }

    var body: some View {
        let mark = RecCardMarks.shared.mark(movie.movieId.id)
        Button {
            onOpen()
            push(.details(movie))
        } label: {
            PosterCard(title: movie.name, subtitle: mark?.action.confirmation ?? subtitle, poster: movie.poster, rank: rank, progress: progress, width: width)
                .opacity(mark == nil ? 1 : 0.35)
        }
        .buttonStyle(.plain)
        .contextMenu {
            if let id = movie.movieId.id {
                TitleMenu(titleId: id)
            }
        }
    }
}

/// «Не моё», «Скрыть», «Уже смотрел», «Не сегодня», or «Вернуть» once one was chosen.
struct TitleMenu: View {
    let titleId: String

    var body: some View {
        if RecCardMarks.shared.mark(titleId) != nil {
            Button(L("Вернуть"), image: .hi("arrow.uturn.backward")) { RecCardMarks.shared.undo(titleId) }
        } else {
            ForEach([TitleAction.notForMe, .hidden, .seen, .notToday], id: \.self) { action in
                Button(action.title, image: .hi(action.symbol)) { RecCardMarks.shared.apply(action, to: titleId) }
            }
        }
    }
}

/// A row's heading; with `action` it opens the whole list.
struct SectionHeader: View {
    let title: String
    var action: (() -> Void)?

    var body: some View {
        if let action {
            Button(action: action) {
                HStack(spacing: 6) {
                    text
                    Image(hi: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            text
        }
    }

    private var text: some View {
        Text(verbatim: title)
            .font(.system(size: 20, weight: .bold))
            .foregroundStyle(.white)
            .lineLimit(1)
    }
}

/// A heading and cards scrolling sideways under it.
struct CardRow<Item: Identifiable, Card: View>: View {
    let title: String
    let items: [Item]
    var spacing: CGFloat = 12
    var seeAll: (() -> Void)?
    @ViewBuilder let card: (Item) -> Card

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: title, action: seeAll)
                .padding(.horizontal, KP.gutter)
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: spacing) {
                    ForEach(items) { card($0) }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, KP.gutter, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
        }
    }
}

/// Three posters to a line.
struct MovieGrid: View {
    let movies: [MovieSimple]
    var onOpen: () -> Void = {}
    var onEnd: () -> Void = {}

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
            ForEach(movies) { movie in
                MovieCard(movie: movie, onOpen: onOpen)
                    .onAppear {
                        if movies.suffix(6).contains(where: { $0.id == movie.id }) { onEnd() }
                    }
            }
        }
        .padding(.horizontal, KP.gutter)
    }
}

/// A capsule to choose with: white while chosen, glass otherwise.
struct Chip: View {
    let title: String
    var selected = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(verbatim: title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(selected ? KP.ink : .white)
                .padding(.horizontal, 16)
                .frame(height: 38)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(selected ? Glass.regular.tint(.white).interactive() : Glass.regular.interactive(), in: .capsule)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct ChipRow<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) { content }
        }
        .contentMargins(.horizontal, KP.gutter, for: .scrollContent)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }
}

/// «Смотреть»: the white capsule.
struct PrimaryLabel: View {
    let title: String
    var icon: String? = "play.fill"
    var loading = false
    var wide = true

    var body: some View {
        HStack(spacing: 8) {
            if loading {
                ProgressView().tint(KP.ink)
            } else if let icon {
                Image(hi: icon).font(.system(size: 16))
            }
            Text(verbatim: title)
                .font(.system(size: 17, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundStyle(KP.ink)
        .padding(.horizontal, 24)
        .frame(maxWidth: wide ? .infinity : nil)
        .frame(height: 50)
        .background(.white, in: .capsule)
        .contentShape(Capsule())
    }
}

/// The system's grouped rows on the app's grey.
struct RowGroup<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    row
                    if row.id != rows.last?.id {
                        Divider().padding(.leading, 53)
                    }
                }
            }
        }
        .background(KP.surface, in: .rect(cornerRadius: KP.groupRadius, style: .continuous))
        .padding(.horizontal, KP.gutter)
    }
}

struct NavigationRow: View {
    let title: String
    let icon: String
    var detail: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(hi: icon)
                    .font(.system(size: 20))
                    .frame(width: 23)
                Text(verbatim: title).font(.system(size: 17))
                Spacer(minLength: 8)
                if let detail {
                    Text(verbatim: detail).font(.system(size: 17)).foregroundStyle(.secondary)
                }
                Image(hi: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// What went wrong and «Повторить».
struct ErrorNote: View {
    let error: any Error
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(hi: "wifi.exclamationmark").font(.system(size: 34)).foregroundStyle(.secondary)
            Text(verbatim: error.kpMessage)
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(L("Повторить"), action: retry)
                .buttonStyle(.glass)
                .controlSize(.large)
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, minHeight: 280)
    }
}

struct EmptyNote: View {
    let text: String
    var icon = "magnifyingglass"

    var body: some View {
        VStack(spacing: 14) {
            Image(hi: icon).font(.system(size: 34)).foregroundStyle(.secondary)
            Text(verbatim: text)
                .font(.system(size: 15))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, minHeight: 240)
    }
}

struct LoadingNote: View {
    var body: some View {
        ProgressView().frame(maxWidth: .infinity, minHeight: 240)
    }
}
