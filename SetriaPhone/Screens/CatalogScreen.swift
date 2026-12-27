import ComposableArchitecture
import SwiftUI

struct CatalogScreen: View {
    let store: StoreOf<PhoneCatalogFeature>

    @Environment(\.push) private var push

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                ChipRow {
                    ForEach(Genres.allCases) { kind in
                        Chip(title: Self.title(kind), selected: kind == store.kind) {
                            store.send(.kindSelected(kind), animation: .smooth(duration: 0.25))
                        }
                    }
                }

                if let error = store.newest.error, store.popular.data == nil {
                    ErrorNote(error: error) { store.send(.reload) }
                } else {
                    row(L("Новинки"), store.newest, .newest, ranked: false)
                    row(L("Популярное"), store.popular, .popular, ranked: true)
                }

                if !store.genres.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: L("Жанры"))
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible())], spacing: 10) {
                            ForEach(store.genres) { genre in
                                Button { push(.genre(genre)) } label: {
                                    Text(verbatim: genre.name)
                                        .font(.system(size: 16, weight: .semibold))
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 16)
                                        .frame(height: 56)
                                        .background(KP.surface, in: .rect(cornerRadius: 16, style: .continuous))
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, KP.gutter)
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .refreshable { store.send(.reload) }
        .kpPage()
        .navigationTitle(L("Каталог"))
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                BarMenu("line.3.horizontal.decrease", L("Списки")) {
                    ForEach(Categories.allCases, id: \.self) { category in
                        Button(category.localized) { push(.category(category)) }
                    }
                }
            }
            .sharedBackgroundVisibility(.hidden)
        }
        .onAppear { store.send(.onAppear) }
    }

    @ViewBuilder
    private func row(_ title: String, _ movies: DataState<[MovieSimple]>, _ category: Categories, ranked: Bool) -> some View {
        if let movies = movies.data {
            if !movies.isEmpty {
                CardRow(title: title, items: Array(movies.enumerated()).map(Ranked.init), seeAll: { push(.category(category)) }) { item in
                    MovieCard(movie: item.movie, rank: ranked && item.index < 10 ? item.index + 1 : nil, width: 108)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: title)
                HStack(spacing: 12) {
                    ForEach(0 ..< 4, id: \.self) { _ in
                        RoundedRectangle(cornerRadius: KP.posterRadius, style: .continuous)
                            .fill(KP.surface)
                            .frame(width: 108, height: 162)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, KP.gutter)
            .clipped()
        }
    }

    private struct Ranked: Identifiable {
        let index: Int
        let movie: MovieSimple

        init(_ element: EnumeratedSequence<[MovieSimple]>.Element) {
            index = element.offset
            movie = element.element
        }

        var id: UUID { movie.id }
    }

    static func title(_ kind: Genres) -> String {
        switch kind {
        case .all: L("Всё")
        case .films: L("Фильмы")
        case .series: L("Сериалы")
        case .cartoons: L("Мультфильмы")
        case .anime: L("Аниме")
        case .show: L("Передачи")
        }
    }
}

/// A list, a genre, a country or a collection: three posters to a line, more as you scroll.
struct ListScreen: View {
    @Bindable var store: StoreOf<ListFeature>

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if let movies = store.movies.data {
                    if movies.isEmpty {
                        EmptyNote(text: L("Здесь пока пусто"), icon: "film")
                    } else {
                        MovieGrid(movies: movies) {} onEnd: {
                            if store.paginationState == .idle { store.send(.loadMore) }
                        }
                    }
                } else if let error = store.movies.error {
                    ErrorNote(error: error) { store.send(.reload) }
                } else {
                    LoadingNote()
                }

                if store.paginationState == .loading { ProgressView() }
            }
            .padding(.vertical, 12)
        }
        .refreshable { store.send(.reload) }
        .kpPage()
        .navigationTitle(store.title)
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            if hasFilter {
                ToolbarItem(placement: .topBarTrailing) {
                    BarMenu("line.3.horizontal.decrease", L("Фильтры")) { filters }
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
        .onAppear { store.send(.onAppear) }
    }

    private var hasFilter: Bool { !store.isCustomMovies && !store.isList }

    @ViewBuilder
    private var filters: some View {
        if store.isCategory || store.isCountry {
            Picker(L("Что показывать"), selection: $store.filterGenre) {
                ForEach(Genres.allCases) { Text(verbatim: CatalogScreen.title($0)).tag($0) }
            }
        }
        if store.state.isCategory(.newest) {
            Picker(L("Порядок"), selection: $store.newFilter) {
                ForEach(NewFilters.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
        } else if !store.isCategory {
            Picker(L("Порядок"), selection: $store.filter) {
                ForEach(Filters.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
        }
    }
}

struct SearchScreen: View {
    @Bindable var store: StoreOf<SearchFeature>

    @State private var kind = SearchKind.all

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                if let movies = store.movies.data, !movies.isEmpty {
                    let shown = movies.filter(kind.matches)
                    if shown.isEmpty {
                        EmptyNote(text: L("Ничего не нашлось — попробуйте другой фильтр"))
                    }
                    MovieGrid(movies: shown) {
                        store.send(.resultOpened)
                    } onEnd: {
                        if store.paginationState == .idle { store.send(.loadMore) }
                    }
                } else if let error = store.movies.error {
                    ErrorNote(error: error) { store.send(.reload) }
                } else if store.query.trimmingCharacters(in: .whitespaces).isEmpty {
                    idle
                } else if store.movies.isLoading {
                    LoadingNote()
                } else {
                    EmptyNote(text: L("Ничего не нашлось"))
                }

                if store.paginationState == .loading {
                    ProgressView().frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.immediately)
        .kpPage()
        .navigationTitle(L("Поиск"))
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                BarMenu("line.3.horizontal.decrease", L("Фильтры")) {
                    Picker(L("Фильтры"), selection: $kind) {
                        ForEach(SearchKind.allCases, id: \.self) { Text(verbatim: $0.title).tag($0) }
                    }
                }
            }
            .sharedBackgroundVisibility(.hidden)
        }
        .onAppear { store.send(.onAppear) }
    }

    /// Nothing typed: where you searched lately, then what's watched now.
    @ViewBuilder
    private var idle: some View {
        if !store.recent.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionHeader(title: L("Недавнее"))
                    Spacer()
                    Button(L("Очистить")) { store.send(.recentCleared, animation: .smooth) }
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, KP.gutter)
                ChipRow {
                    ForEach(store.recent, id: \.self) { query in
                        Chip(title: query) { store.send(.recentTapped(query)) }
                            .contextMenu {
                                Button(L("Убрать из недавних"), image: .hi("trash"), role: .destructive) { store.send(.recentRemoved(query), animation: .smooth) }
                            }
                    }
                }
            }
        }

        if let popular = store.popular.data {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: L("Сейчас смотрят")).padding(.horizontal, KP.gutter)
                MovieGrid(movies: popular.filter(kind.matches))
            }
        } else if let error = store.popular.error {
            ErrorNote(error: error) { store.send(.reload) }
        } else {
            LoadingNote()
        }
    }
}
