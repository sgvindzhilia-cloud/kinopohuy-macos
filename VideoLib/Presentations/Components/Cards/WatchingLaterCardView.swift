import SwiftUI

/// A title in «Продолжить просмотр» and «Досмотреть». A click goes on with it at once: the title's page opens and the
/// player starts where you stopped (a play disc shows under the pointer); a watched one just opens its page. Where you
/// are sits on the poster («1 сезон 7 серия · Дубляж»), what's left at its corner («Ещё 12 серий»), the years and the
/// day you watched under it («2017–2021 · 12.10.2026»). When this Mac played that very episode or film, a bar shows
/// how far, and the line under it says what's left («Осталось 42 мин · 12.10.2026»).
struct WatchingLaterCardView: View {
    private let movie: MovieWatchLater
    private let fixedWidth: CGFloat?

    @State private var hover = false
    @Environment(\.kpMetrics) private var metrics
    @Environment(\.kpWatchHistory) private var history
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// width: nil is the size tier's card width.
    init(movie: MovieWatchLater, width: CGFloat? = nil) {
        self.movie = movie
        fixedWidth = width
    }

    private var simple: MovieSimple { movie.simple }

    /// This Mac's progress, only if it's for where the site says you are: watched on, say, the TV since, a bar for an
    /// earlier episode would be wrong.
    private var progress: WatchHistory? {
        guard !movie.watched, let entry = history[movie.watchLaterId.id], entry.fraction != nil else { return nil }
        guard let place = movie.place else { return entry }
        // By number: the site writes «1 сезон», its ids may read «01».
        func same(_ a: String, _ b: String) -> Bool { Int(a).map { $0 == Int(b) } ?? (a == b) }
        return same(entry.season, place.season) && same(entry.episode, place.episode) ? entry : nil
    }

    /// Where you are in a series («1 сезон 7 серия»), or a film's year.
    private var subtitle: String? {
        if let place = movie.place { return L("\(place.season) сезон \(place.episode) серия") }
        let years = movie.years
        return years.isEmpty ? nil : years
    }

    var body: some View {
        KPRouteLink(route: movie.watched ? .details(simple) : .watch(simple)) {
            KPPosterCard(
                title: movie.name,
                subtitle: subtitle,
                progress: progress?.fraction,
                width: fixedWidth ?? metrics.card,
                interactive: RecCardMarks.shared.mark(movie.watchLaterId.id) == nil
            ) {
                // Decoded at the card's fixed pixel size whatever the tier, so the title's page finds it in memory.
                KPRemoteImage(url: movie.cover, downsample: KP.cardPosterPixels())
                    .overlay {
                        if !movie.watched {
                            playDisc
                        }
                    }
            }
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .accessibilityHint(Text(verbatim: movie.watched ? L("Открывает страницу") : L("Продолжает просмотр")))
        .opacity(movie.watched ? 0.55 : 1)
        .disabled(movie.watchLaterId.id == nil)
        // «Убрать из ряда», «Это смотрел не я», «Не моё» from the menu: the poster says so, with «Вернуть».
        .overlay(alignment: .top) {
            RecCardMarkOverlay(titleId: movie.watchLaterId.id, width: fixedWidth ?? metrics.card)
        }
    }

    /// A click plays: the white disc says so under the pointer.
    private var playDisc: some View {
        Image(hi: "play.fill")
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(KP.ink)
            .offset(x: 1)
            .frame(width: 42, height: 42)
            .background(Circle().fill(KP.fg))
            .opacity(hover ? 1 : 0)
            .scaleEffect(hover || reduceMotion ? 1 : 0.8)
            .animation(.smooth(duration: 0.22), value: hover)
            .allowsHitTesting(false)
    }
}

extension WatchingLaterCardView: Equatable {
    nonisolated static func == (lhs: WatchingLaterCardView, rhs: WatchingLaterCardView) -> Bool {
        lhs.movie == rhs.movie
    }
}

extension View {
    /// The continue list's right-click menu: go on watching, open the page, take it off the row («Убрать из ряда», the
    /// site's progress stays), «Это смотрел не я», «Не моё», mark it watched (or not), take it off the list.
    /// onAction: a screen that records these itself and redraws (e.g. «Досмотреть»'s segments); nil records them here
    /// and the card shows what was done.
    func kpWatchingMenu(_ movie: MovieWatchLater, switchWatched: @escaping () -> Void, remove: @escaping () -> Void, onAction: ((TitleAction) -> Void)? = nil) -> some View {
        modifier(WatchingMenu(movie: movie, switchWatched: switchWatched, remove: remove, onAction: onAction))
    }
}

private struct WatchingMenu: ViewModifier {
    let movie: MovieWatchLater
    let switchWatched: () -> Void
    let remove: () -> Void
    let onAction: ((TitleAction) -> Void)?

    @Environment(\.kpNavigate) private var navigate

    func body(content: Content) -> some View {
        content.contextMenu {
            if !movie.watched {
                Button {
                    navigate(.watch(movie.simple))
                } label: {
                    Label { Text(verbatim: L("Продолжить просмотр")) } icon: { Image(hi: "play.fill") }
                }
            }
            Button {
                navigate(.details(movie.simple))
            } label: {
                Label { Text(verbatim: L("Подробнее")) } icon: { Image(hi: "info.circle") }
            }
            if let titleId = movie.watchLaterId.id {
                Divider()
                // «Бросил» only where the screen can ask about the site's list too («Досмотреть»); no «Уже смотрел»:
                // «Отметить как просмотренное» below says it to the site as well.
                TitleFeedbackMenuItems(
                    titleId: titleId,
                    actions: movie.watched ? [.notMe, .notForMe, .hidden]
                        : (onAction == nil ? [.continueHidden] : [.continueHidden, .dropped]) + [.notMe, .notForMe, .hidden, .notToday],
                    perform: onAction
                )
            }
            Divider()
            Button {
                switchWatched()
            } label: {
                Label {
                    Text(verbatim: movie.watched ? L("Отметить как непросмотренное") : L("Отметить как просмотренное"))
                } icon: {
                    Image(hi: movie.watched ? "eye.slash" : "checkmark.circle")
                }
            }
            Button(role: .destructive) {
                remove()
            } label: {
                Label { Text(verbatim: L("Убрать из списка")) } icon: { Image(hi: "trash") }
            }
        }
    }
}
