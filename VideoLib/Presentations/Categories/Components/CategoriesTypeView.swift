import SwiftUI

/// One kind of title in «Каталог»: its genres as capsules.
struct CategoriesTypeView: View {
    private let type: MovieType

    init(type: MovieType) {
        self.type = type
    }

    @Environment(\.kpMetrics) private var metrics

    var body: some View {
        VStack(alignment: .leading, spacing: metrics.stackGap + 4) {
            HStack(alignment: .firstTextBaseline) {
                KPSectionTitle(title: type.name, count: type.genres.count)
                Spacer()
                KPRouteLink(route: .genre(.init(name: type.name, genreId: type.typeId))) {
                    HStack(spacing: 4) {
                        Text(verbatim: L("Все"))
                        Image(hi: "chevron.right").font(.system(size: 11, weight: .bold))
                    }
                    .font(KP.font(13, .semibold))
                    .foregroundStyle(KP.fg55)
                }
                .buttonStyle(.plain)
            }

            FlowLayout(spacing: 8) {
                ForEach(type.genres) { genre in
                    GenreChip(genre: genre)
                }
            }
        }
        .kpGutter()
    }
}

/// A genre as a pill (KPPill's size), white under the pointer.
private struct GenreChip: View {
    let genre: MovieGenre
    @State private var hover = false
    @Environment(\.kpMetrics) private var metrics

    var body: some View {
        KPRouteLink(route: .genre(genre)) {
            Text(verbatim: genre.name)
                .font(KP.font(metrics.pillFont, .medium))
                .foregroundStyle(hover ? KP.ink : KP.fg80)
                .padding(.horizontal, metrics.pillPaddingH)
                .padding(.vertical, metrics.pillPaddingV)
                .kpPillGround(selected: hover)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .animation(.snappy(duration: 0.15), value: hover)
    }
}

extension CategoriesTypeView: Equatable {
    nonisolated static func == (lhs: CategoriesTypeView, rhs: CategoriesTypeView) -> Bool {
        lhs.type.id == rhs.type.id
    }
}
