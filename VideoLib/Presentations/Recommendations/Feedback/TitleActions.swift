import SwiftUI

// MARK: - On the poster

/// Over a poster acted on: the picture dims, a line says what happened, «Вернуть» takes it back; after «Уже смотрел»,
/// «Как вам?» with the three levels. Lies over the card's link, not inside it, so its buttons get the clicks.
struct RecCardMarkOverlay: View {
    let titleId: String?
    let width: CGFloat
    var aspect: CGFloat = 1.5

    private var marks: RecCardMarks { .shared }

    var body: some View {
        if let titleId, let mark = marks.mark(titleId) {
            ZStack {
                RoundedRectangle(cornerRadius: KP.posterRadius, style: .continuous)
                    .fill(.black.opacity(0.68))
                    .allowsHitTesting(false)

                VStack(spacing: 9) {
                    Image(hi: mark.rated.map(\.activeSymbol) ?? mark.action.symbol)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(KP.fg)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(KP.chipStrong))
                        .contentTransition(.symbolEffect(.replace))
                        .allowsHitTesting(false)

                    Text(verbatim: mark.rated.map { L("Учтём: «\($0.title.lowercased())»") } ?? mark.action.confirmation)
                        .font(KP.font(12.5, .semibold))
                        .foregroundStyle(KP.fg)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .contentTransition(.opacity)
                        .allowsHitTesting(false)

                    if mark.action == .seen {
                        VStack(spacing: 6) {
                            Text(verbatim: L("Как вам?"))
                                .font(KP.font(11.5, .medium))
                                .foregroundStyle(KP.fg55)
                                .allowsHitTesting(false)
                            HStack(spacing: 6) {
                                ForEach(TasteLevel.allCases, id: \.self) { level in
                                    Button {
                                        marks.rate(level, titleId)
                                    } label: {
                                        Image(hi: mark.rated == level ? level.activeSymbol : level.symbol)
                                    }
                                    .buttonStyle(KPIconButtonStyle(diameter: 28))
                                    .help(level.title)
                                }
                            }
                        }
                    }

                    Button {
                        marks.undo(titleId)
                    } label: {
                        Text(verbatim: L("Вернуть"))
                    }
                    .buttonStyle(KPSecondaryButtonStyle(size: 12))
                    .help(L("Отменить: тайтл снова будет в рекомендациях"))
                }
                .padding(10)
            }
            .frame(width: width, height: width * aspect)
            .transition(.opacity)
        }
    }
}

// MARK: - The poster's menu

extension View {
    /// A title card's right-click menu for recommendations: «Не моё», «Скрыть», «Уже смотрел», «Не сегодня», or
    /// «Вернуть» once one was chosen.
    func kpTitleFeedbackMenu(_ titleId: String?) -> some View {
        modifier(TitleFeedbackMenu(titleId: titleId))
    }
}

private struct TitleFeedbackMenu: ViewModifier {
    let titleId: String?

    func body(content: Content) -> some View {
        if let titleId {
            content.contextMenu {
                TitleFeedbackMenuItems(titleId: titleId, actions: [.notForMe, .hidden, .seen, .notToday])
            }
        } else {
            content
        }
    }
}

/// The recommendation items of a card's menu; with an action already on the card, «Вернуть» first.
struct TitleFeedbackMenuItems: View {
    let titleId: String
    let actions: [TitleAction]
    /// Instead of recording here (a screen that records and redraws itself, e.g. «Досмотреть»).
    var perform: ((TitleAction) -> Void)?

    private var marks: RecCardMarks { .shared }

    var body: some View {
        if let mark = marks.mark(titleId) {
            Button {
                marks.undo(titleId)
            } label: {
                Label {
                    Text(verbatim: L("Вернуть («\(mark.action.title)»)"))
                } icon: {
                    Image(hi: "arrow.uturn.backward")
                }
            }
            Divider()
        }
        ForEach(actions, id: \.self) { action in
            Button {
                if let perform {
                    perform(action)
                } else {
                    marks.apply(action, to: titleId)
                }
            } label: {
                Label {
                    Text(verbatim: action.title)
                } icon: {
                    Image(hi: action.symbol)
                }
            }
            .help(action.help)
        }
    }
}
