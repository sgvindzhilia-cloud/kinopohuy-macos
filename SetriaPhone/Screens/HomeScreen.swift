import ComposableArchitecture
import SwiftUI

/// The film of the evening over the whole width, turning every 10 s, then what you're watching, new episodes, the
/// personal rows and the site's.
struct HomeScreen: View {
    @Bindable var store: StoreOf<HomeFeature>

    @Environment(\.push) private var push
    @Environment(\.kpWatchHistory) private var history
    /// 0 at the very top, 1 once the film has moved up under the logo.
    @State private var scrolled = 0.0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                hero
                    .onScrollVisibilityChange(threshold: 0.2) { store.send(.heroVisible($0)) }

                if !store.continueWatching.isEmpty {
                    CardRow(title: L("Продолжить просмотр"), items: store.continueWatching, seeAll: { store.send(.delegate(.showWatchingLater)) }) { movie in
                        ContinueCard(movie: movie, width: 136) {
                            store.send(.switchWatched(movie))
                        } remove: {
                            store.send(.remove(movie))
                        }
                    }
                }

                if !store.newEpisodes.isEmpty {
                    CardRow(title: L("Новые серии"), items: store.newEpisodes, seeAll: { store.send(.seriesUpdatesTapped) }) { episode in
                        Button { push(.details(episode.simple)) } label: {
                            PosterCard(title: episode.name, subtitle: episode.place, poster: episode.poster, width: 116)
                        }
                        .buttonStyle(.plain)
                    }
                }

                ForEach(store.recRows) { row in
                    CardRow(title: row.title, items: row.items) { item in
                        MovieCard(movie: item.title.simple, width: 116) { store.send(.recOpened(item.id)) }
                    }
                }

                if store.recRows.isEmpty, let similar = store.similar {
                    CardRow(title: L("Похоже на «\(similar.name)»"), items: similar.movies) { MovieCard(movie: $0, width: 116) }
                }

                if let categories = store.categories.data {
                    ForEach(categories) { category in
                        CardRow(title: category.title, items: category.movies, seeAll: { push(.category(category.category)) }) { movie in
                            MovieCard(movie: movie, rank: category.category == .popular ? rank(movie, in: category.movies) : nil, width: 116)
                        }
                    }

                    // The next row once this comes into view.
                    Color.clear
                        .frame(height: 1)
                        .onScrollVisibilityChange { visible in
                            if visible, store.paginationState == .idle { store.send(.loadMore()) }
                        }
                        .id(categories.count)
                }

                if store.paginationState == .loading {
                    ProgressView().frame(maxWidth: .infinity)
                } else if store.paginationState.error != nil {
                    Button(L("Повторить")) { store.send(.loadMore(reset: true)) }
                        .buttonStyle(.glass)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .ignoresSafeArea(edges: .top)
        .onScrollGeometryChange(for: Double.self, of: Self.shade) { _, value in
            scrolled = value
        }
        .refreshable { store.send(.reload) }
        .overlay {
            if let error = store.categories.error {
                ErrorNote(error: error) { store.send(.reload) }
            }
        }
        .kpPage()
        .overlay(alignment: .top) { TopGround(strength: scrolled) }
        .overlay(alignment: .top) {
            HStack(spacing: 7) {
                Image(.appLogo)
                    .resizable()
                    .scaledToFit()
                    .frame(height: 20)
                Text(verbatim: "Setria").font(.system(size: 19, weight: .bold))
                Spacer(minLength: 0)
                BarButton("bell", L("Новые серии")) { store.send(.seriesUpdatesTapped) }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, KP.gutter)
            .frame(height: 56)
        }
        .toolbarVisibility(.hidden, for: .navigationBar)
        .onAppear { store.send(.onAppear) }
        .alert($store.scope(state: \.alert, action: \.alert))
    }

    /// How far the page has moved up, 0…1 over its first 80 points. In steps, so it isn't redrawn at every point.
    private nonisolated static func shade(_ geometry: ScrollGeometry) -> Double {
        let moved: CGFloat = geometry.contentOffset.y + geometry.contentInsets.top
        let part: Double = min(1.0, max(0.0, Double(moved) / 80.0))
        let steps: Double = (part * 20.0).rounded()
        return steps / 20.0
    }

    private func rank(_ movie: MovieSimple, in movies: [MovieSimple]) -> Int? {
        movies.firstIndex { $0.id == movie.id }.flatMap { $0 < 10 ? $0 + 1 : nil }
    }

    // MARK: - The banner

    @ViewBuilder
    private var hero: some View {
        if store.slides.indices.contains(store.heroIndex) {
            let slide = store.slides[store.heroIndex]
            let movie = slide.details
            let simple = MovieSimple(movieId: movie.movieId, name: movie.nameRussian, poster: movie.poster)

            HeroPicture(url: movie.hposter.isEmpty ? movie.poster : movie.hposter, small: movie.poster, height: 580)
                .overlay(alignment: .bottom) {
                    VStack(spacing: 0) {
                        Text(verbatim: movie.nameRussian)
                            .font(.system(size: 34, weight: .bold))
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                            .minimumScaleFactor(0.6)
                        Text(verbatim: movie.heroFacts.joined(separator: " · "))
                            .font(.system(size: 14))
                            .foregroundStyle(.white.opacity(0.75))
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .padding(.top, 8)
                        HStack(spacing: 10) {
                            Button {
                                opened(slide)
                                push(.watch(simple))
                            } label: {
                                PrimaryLabel(title: L("Смотреть"), wide: false)
                            }
                            .buttonStyle(.plain)

                            Button {
                                opened(slide)
                                push(.details(simple))
                            } label: {
                                Picto(name: "info.circle", size: 20 * 1.2)
                                    .foregroundStyle(.white)
                                    .frame(width: 50, height: 50)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.interactive(), in: .circle)
                            .accessibilityLabel(L("Подробнее"))
                        }
                        .padding(.top, 18)

                        if store.slides.count > 1 {
                            HStack(spacing: 6) {
                                ForEach(store.slides.indices, id: \.self) { index in
                                    Capsule()
                                        .fill(.white.opacity(index == store.heroIndex ? 1 : 0.35))
                                        .frame(width: index == store.heroIndex ? 20 : 7, height: 7)
                                }
                            }
                            .padding(.top, 18)
                            .accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, KP.gutter)
                }
                .foregroundStyle(.white)
                .contentShape(Rectangle())
                .onTapGesture {
                    opened(slide)
                    push(.details(simple))
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 30).onEnded { value in
                        guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
                        let count = store.slides.count
                        let next = (store.heroIndex + (value.translation.width < 0 ? 1 : count - 1)) % count
                        store.send(.heroSelected(next), animation: .easeInOut(duration: 0.4))
                    }
                )
                .id(movie.movieId)
                .transition(.opacity)
                .animation(.easeInOut(duration: 0.5), value: store.heroIndex)
        } else if store.heroFailed || store.categories.error != nil {
            Color.clear.frame(height: 110)
        } else {
            LoadingNote().frame(height: 580)
        }
    }

    private func opened(_ slide: HomeFeature.HeroSlide) {
        if let id = slide.recId { store.send(.recOpened(id)) }
    }
}

/// Behind the logo and the bell: nothing while the film is at the top, and as the page moves up under them, a soft
/// blur, as under the system's own bars.
private struct TopGround: View {
    let strength: Double

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
                .opacity(strength)
            LinearGradient(colors: [KP.bg.opacity(0.7), KP.bg.opacity(0.4)], startPoint: .top, endPoint: .bottom)
                .opacity(strength)
        }
        // Melts away downwards, without an edge.
        .mask {
            LinearGradient(
                stops: [
                    .init(color: .black, location: 0),
                    .init(color: .black, location: 0.5),
                    .init(color: .clear, location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
        .frame(height: 84)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
    }
}

/// A title's large picture from the very top of the screen, melting into the page.
struct HeroPicture: View {
    let url: String
    /// The card's own poster: there at once, under the large one.
    let small: String?
    let height: CGFloat

    var body: some View {
        Color.clear
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .overlay {
                ZStack {
                    if let small, small != url {
                        Picture(url: small, size: CGSize(width: 140, height: 210))
                    }
                    Picture(url: url, size: CGSize(width: 430, height: 645), clear: small != nil)
                }
            }
            .clipped()
            .overlay {
                LinearGradient(
                    stops: [
                        .init(color: KP.bg.opacity(0.28), location: 0), // the clock stays readable
                        .init(color: KP.bg.opacity(0), location: 0.22),
                        .init(color: KP.bg.opacity(0), location: 0.42),
                        .init(color: KP.bg.opacity(0.78), location: 0.74),
                        .init(color: KP.bg, location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            }
    }
}

/// A title you're in the middle of: a touch goes on with it at once.
struct ContinueCard: View {
    let movie: MovieWatchLater
    var width: CGFloat?
    let toggleWatched: () -> Void
    let remove: () -> Void

    @Environment(\.push) private var push
    @Environment(\.kpWatchHistory) private var history

    /// This iPhone's progress, only if it's for where the site says you are.
    private var progress: Double? {
        guard !movie.watched, let entry = history[movie.watchLaterId.id], let fraction = entry.fraction else { return nil }
        guard let place = movie.place else { return fraction }
        return Int(entry.season) == Int(place.season) && Int(entry.episode) == Int(place.episode) ? fraction : nil
    }

    var body: some View {
        Button {
            push(movie.watched ? .details(movie.simple) : .watch(movie.simple))
        } label: {
            PosterCard(
                title: movie.name,
                subtitle: movie.place.map { L("\($0.season) сезон \($0.episode) серия") },
                poster: movie.cover, progress: progress, width: width
            )
            .opacity(movie.watched ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(L("О фильме"), image: .hi("info.circle")) { push(.details(movie.simple)) }
            Button(movie.watched ? L("Не досмотрено") : L("Досмотрено"), image: .hi("checkmark.circle"), action: toggleWatched)
            Button(L("Убрать из списка"), image: .hi("trash"), role: .destructive, action: remove)
        }
    }
}
