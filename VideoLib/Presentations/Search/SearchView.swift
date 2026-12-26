import ComposableArchitecture
import Defaults
import SwiftUI

/// A big search field under the top bar (typing searches as you go), the results in a grid under it. With nothing
/// typed: «Недавние запросы» (the last searches that led to a title) and «Популярно сейчас».
struct SearchView: View {
    @Bindable var store: StoreOf<SearchFeature>

    @FocusState private var fieldFocused: Bool
    @Environment(\.kpMetrics) private var metrics
    @State private var kind = SearchKind.all

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: metrics.sectionGap - 6) {
                HStack(spacing: 10) {
                    field
                    filter
                }
                .kpGutter()

                if let movies = store.movies.data, !movies.isEmpty {
                    let shown = movies.filter(kind.matches)
                    KPGrid(items: shown) { movie in
                        CardView(movie: movie) {
                            store.send(.resultOpened)
                        }
                        .equatable()
                        .onAppear {
                            if store.paginationState == .idle, shown.suffix(12).contains(where: { $0.id == movie.id }) {
                                store.send(.loadMore)
                            }
                        }
                    }
                    if shown.isEmpty, store.paginationState != .loading {
                        KPEmptyView(message: L("Ничего не нашлось — попробуйте другой фильтр"), symbol: "line.3.horizontal.decrease")
                            .frame(height: 300)
                    }
                    // Few of this kind among what's loaded: more pages, up to a limit, until there's a screenful.
                    Color.clear
                        .frame(height: 0)
                        .task(id: "\(movies.count) \(kind) \(store.paginationState == .idle)") {
                            if kind != .all, shown.count < 12, movies.count < 250, store.paginationState == .idle {
                                store.send(.loadMore)
                            }
                        }
                } else if let error = store.movies.error {
                    KPErrorView(message: error.kpMessage) { store.send(.reload) }
                        .frame(height: 300)
                } else if store.query.trimmingCharacters(in: .whitespaces).isEmpty {
                    idle
                } else if let movies = store.movies.data, movies.isEmpty {
                    KPEmptyView(message: L("Ничего не нашлось"), symbol: "magnifyingglass")
                        .frame(height: 300)
                } else if store.movies.isLoading {
                    KPLoadingView().frame(height: 200)
                }

                if store.paginationState == .loading {
                    placeholders(6)
                }
            }
            .kpBelowTopBar()
            .padding(.bottom, metrics.screenBottom)
        }
        .scrollIndicators(.automatic)
        .onAppear {
            store.send(.onAppear)
            fieldFocused = true
        }
        .kpScreenBackground()
    }

    /// The system's glass capsule, as wide as the page.
    private var field: some View {
        HStack(spacing: 8) {
            Image(hi: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(KP.fg55)
            TextField(text: $store.query) {
                Text(verbatim: L("Фильмы, сериалы, мультфильмы…"))
            }
            .textFieldStyle(.plain)
            .font(KP.font(15))
            .foregroundStyle(KP.fg)
            .focused($fieldFocused)
            if !store.query.isEmpty {
                Button {
                    store.query = ""
                    fieldFocused = true
                } label: {
                    Image(hi: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(KP.fg55)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(L("Очистить"))
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 40)
        .frame(maxWidth: .infinity)
        .contentShape(Capsule())
        .onTapGesture { fieldFocused = true }
        .kpGlass(in: Capsule())
    }

    /// What kind of titles to show, as a round glass button beside the field; white while one is chosen.
    private var filter: some View {
        Menu {
            Picker(L("Фильтры"), selection: $kind) {
                ForEach(SearchKind.allCases, id: \.self) { kind in
                    Text(verbatim: kind.title).tag(kind)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Label(L("Фильтры"), image: "hi.line.3.horizontal.decrease")
        }
        .kpGlassMenu(diameter: 40, active: kind != .all)
        .help(L("Фильтры"))
    }

    /// Nothing typed yet: where you searched lately, then what's watched now.
    @ViewBuilder
    private var idle: some View {
        VStack(alignment: .leading, spacing: metrics.sectionGap) {
            if !store.recent.isEmpty {
                VStack(alignment: .leading, spacing: metrics.stackGap) {
                    HStack(alignment: .firstTextBaseline) {
                        KPSectionTitle(title: L("Недавние запросы"))
                        Spacer()
                        QuietTextButton(title: L("Очистить")) {
                            store.send(.recentCleared, animation: .smooth(duration: 0.3))
                        }
                    }
                    FlowLayout(spacing: 8) {
                        ForEach(store.recent, id: \.self) { query in
                            KPPill(title: query) {
                                store.send(.recentTapped(query))
                                fieldFocused = true
                            }
                            .contextMenu {
                                Button {
                                    store.send(.recentRemoved(query), animation: .smooth(duration: 0.3))
                                } label: {
                                    Text(verbatim: L("Убрать из недавних"))
                                }
                            }
                        }
                    }
                }
                .kpGutter()
                .transition(.opacity)
            }

            if let popular = store.popular.data, !popular.isEmpty {
                VStack(alignment: .leading, spacing: metrics.stackGap) {
                    KPSectionTitle(title: L("Популярно сейчас"))
                        .kpGutter()
                    KPGrid(items: popular.filter(kind.matches)) { movie in
                        CardView(movie: movie)
                            .equatable()
                    }
                }
                .transition(.opacity)
            } else if store.popular.isLoading {
                VStack(alignment: .leading, spacing: metrics.stackGap) {
                    KPSectionTitle(title: L("Популярно сейчас"))
                        .kpGutter()
                    placeholders(6)
                }
            } else if store.recent.isEmpty {
                KPEmptyView(message: L("Начните вводить название — результаты появятся сразу"), symbol: "text.magnifyingglass")
                    .frame(height: 300)
            }
        }
    }

    private func placeholders(_ count: Int) -> some View {
        HStack(alignment: .top, spacing: metrics.cardGap) {
            ForEach(0 ..< count, id: \.self) { _ in KPPosterPlaceholder() }
        }
        .kpGutter()
    }
}

/// «Очистить»: a quiet text button that brightens under the pointer.
private struct QuietTextButton: View {
    let title: String
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Text(verbatim: title)
                .font(KP.font(13, .semibold))
                .foregroundStyle(hover ? KP.fg : KP.fg55)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .animation(.snappy(duration: 0.15), value: hover)
    }
}

/// The search's filter: by the kind the site marks on each poster.
private enum SearchKind: CaseIterable {
    case all, films, series, cartoons, anime, shows

    var title: String {
        switch self {
        case .all: L("Всё")
        case .films: L("Фильмы")
        case .series: L("Сериалы")
        case .cartoons: L("Мультфильмы")
        case .anime: L("Аниме")
        case .shows: L("Передачи")
        }
    }

    func matches(_ movie: MovieSimple) -> Bool {
        switch (self, movie.cat) {
        case (.all, _), (.films, .film?), (.series, .series?), (.cartoons, .cartoon?), (.anime, .anime?), (.shows, .show?): true
        default: false
        }
    }
}
