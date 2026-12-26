import SwiftUI

/// A title's poster (2:3) as in the TV app: the name and the facts lie on its darkened foot, centred, inside a hairline
/// edge. Under the pointer it grows a little. The caller wraps it in a link or a button.
struct KPPosterCard<Poster: View>: View {
    var title: String?
    var subtitle: String?
    /// The countries that made it, on a line of its own; empty or nil: not known.
    var producer: String?
    /// Its place in a top («1»), large at the top left; the rating then goes to the right.
    var rank: Int?
    /// Top left: the rating («7.8»), as on the site, a dark badge.
    var rating: String?
    var ratingColor: Color = .black.opacity(0.62)
    /// Top right: what it is («Сериал»), when the row mixes kinds.
    var kind: String?
    /// Over the name: what's new or where you are («2 сезон 5 серия»).
    var note: String?
    /// 0…1: watched so far, a bar along the bottom.
    var progress: Double?
    /// nil: the size tier's card width.
    var width: CGFloat?
    /// Height over width: 1.5 for a poster, 0.6 for a collection's wide cover.
    var aspect: CGFloat = 1.5
    /// false: it doesn't grow under the pointer (a card dimmed by «Скрыть» or «Не моё», under its note).
    var interactive = true
    @ViewBuilder var poster: () -> Poster

    @State private var hover = false
    @Environment(\.kpMetrics) private var metrics
    @Environment(\.kpScrollState) private var scrollState

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: KP.posterRadius, style: .continuous) }
    private var hasCaption: Bool { title != nil || subtitle != nil || note != nil }

    var body: some View {
        let width = width ?? metrics.card
        let height = width * aspect
        poster()
            .frame(width: width, height: height)
            .scaleEffect(KPDemo.posterScale, anchor: .top)
            .overlay(alignment: .bottom) {
                if hasCaption {
                    // Dark enough at the foot to cover the name printed on the poster itself.
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .black.opacity(0.55), location: 0.4),
                            .init(color: .black.opacity(0.88), location: 0.75),
                            .init(color: .black.opacity(0.94), location: 1),
                        ],
                        startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: height * 0.62)
                }
            }
            .overlay(alignment: .bottom) { caption(width: width) }
            .overlay(alignment: .topLeading) {
                if let rank {
                    Text(verbatim: "\(rank)")
                        .font(KP.font(34, .bold))
                        .foregroundStyle(LinearGradient(colors: [.white, .white.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                        .padding(.leading, 11)
                        .padding(.top, 6)
                } else if let rating {
                    KPBadge(text: rating, color: ratingColor).padding(8)
                }
            }
            .overlay(alignment: .topTrailing) {
                if let kind {
                    KPBadge(text: kind).padding(8)
                } else if rank != nil, let rating {
                    KPBadge(text: rating, color: ratingColor).padding(8)
                }
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(.white.opacity(lifted ? 0.4 : 0.16), lineWidth: 1)
            }
            .scaleEffect(lifted ? 1.04 : 1)
            .animation(.spring(response: 0.32, dampingFraction: 0.72), value: interactive)
            .contentShape(shape)
            .onHover { inside in
                // Cards gliding under a still pointer while scrolling don't light up (leaving always counts).
                if inside, scrollState?.isScrolling == true { return }
                hover = inside
            }
            .animation(.spring(response: 0.32, dampingFraction: 0.72), value: hover)
            .zIndex(hover ? 1 : 0)
    }

    private func caption(width: CGFloat) -> some View {
        VStack(spacing: 3) {
            if let note {
                Text(verbatim: note)
                    .font(KP.font(11, .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
            }
            if let title {
                Text(verbatim: title)
                    .font(KP.font(15, .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .help(title)
            }
            if let subtitle {
                Text(verbatim: subtitle)
                    .font(KP.font(11))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
            }
            if let producer, !producer.isEmpty {
                Text(verbatim: L("Пр-во: \(producer)"))
                    .font(KP.font(11))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
                    .help(L("Производство: \(producer)"))
            }
            if let progress {
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.25))
                    Capsule().fill(.white)
                        .frame(width: max(4, (width - 24) * min(1, max(0, progress))))
                }
                .frame(width: width - 24, height: 4)
                .padding(.top, 5)
            }
        }
        .multilineTextAlignment(.center)
        .frame(width: width - 20)
        .padding(.bottom, 12)
    }

    /// Grown and lit: under the pointer, unless it's a card that stays still.
    private var lifted: Bool {
        hover && interactive
    }
}
