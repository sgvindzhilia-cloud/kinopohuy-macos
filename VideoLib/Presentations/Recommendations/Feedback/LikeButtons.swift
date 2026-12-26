import ComposableArchitecture
import RecommenderCore
import SwiftUI

/// Like and dislike in one glass capsule, in the row of a title's buttons: the chosen one is filled, pressing it again
/// takes it back. They teach the recommendations and stay on this Mac.
struct LikeButtons: View {
    let store: StoreOf<FeedbackBarFeature>

    @Environment(\.kpMetrics) private var metrics

    private var liked: Bool { store.level == .like || store.level == .love }
    private var disliked: Bool { store.level == .notForMe }

    var body: some View {
        HStack(spacing: 0) {
            thumb("hand.thumbsup", on: liked, help: liked ? L("Убрать лайк") : L("Нравится")) {
                // «Обожаю», set after watching, is a like here too: pressing takes it back.
                store.send(.levelTapped(store.level == .love ? .love : .like), animation: .snappy(duration: 0.22))
            }
            thumb("hand.thumbsdown", on: disliked, help: disliked ? L("Убрать дизлайк") : L("Не нравится")) {
                store.send(.levelTapped(.notForMe), animation: .snappy(duration: 0.22))
            }
        }
        .padding(.horizontal, 4)
        .kpClearGlass(in: Capsule())
        .opacity(store.isLoaded ? 1 : 0.6)
        .onAppear {
            store.send(.onAppear)
        }
    }

    private func thumb(_ symbol: String, on: Bool, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            KPHoverable { hover in
                Image(hi: on ? symbol + ".fill" : symbol)
                    .font(.system(size: metrics.control * 0.4, weight: .semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .foregroundStyle(on || hover ? KP.fg : KP.fg80)
                    .frame(width: metrics.control, height: metrics.control)
                    .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(Text(verbatim: help))
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
