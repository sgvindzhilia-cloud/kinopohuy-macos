import RecommenderCore
import SwiftUI

/// A recommended title on Home: a clean poster, the name and the reason under it («Похоже на «Мост»»); the reason in
/// full under the pointer. Opening it goes through `onOpen` (the recommender learns an
/// opened card isn't one to tire of).
struct RecCardView: View {
    let item: RecItem
    var width: CGFloat?
    let onOpen: () -> Void

    @Environment(\.kpNavigate) private var navigate

    var body: some View {
        Button {
            onOpen()
            navigate(.details(item.title.simple))
        } label: {
            // A clean poster, as in the site's rows; the reason is the line under the name, where the year usually is.
            KPPosterCard(
                title: item.title.name,
                subtitle: item.title.cardSubtitle,
                rating: item.title.cornerRating.map(KP.ratingText),
                ratingColor: item.title.cornerRating.map(KP.ratingColor) ?? .black.opacity(0.62),
                width: width
            ) {
                KPRemoteImage(url: item.title.poster, downsample: KP.cardPosterPixels())
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(.isLink)
        .help(item.rec.reason.long)
    }
}

extension RecCardView: Equatable {
    nonisolated static func == (lhs: RecCardView, rhs: RecCardView) -> Bool {
        lhs.item == rhs.item && lhs.width == rhs.width
    }
}
