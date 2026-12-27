import ComposableArchitecture
import Defaults
import SwiftUI

/// «Моё»: what to finish, the bookmarks, new episodes, the dice and the account.
struct MineScreen: View {
    let store: StoreOf<PhoneFeature>

    @Default(.isLoggedIn) private var isLoggedIn

    var body: some View {
        let watching = store.scope(state: \.watchingLater, action: \.watchingLater)
        let unfinished = (watching.movies.data ?? []).filter { !$0.watched }

        ScrollView {
            VStack(spacing: 24) {
                if isLoggedIn {
                    if !unfinished.isEmpty {
                        CardRow(title: L("Досмотреть"), items: unfinished, seeAll: { store.send(.openMine(.watchingLater)) }) { movie in
                            ContinueCard(movie: movie, width: 128) {
                                watching.send(.switchWatched(movie))
                            } remove: {
                                watching.send(.remove(movie))
                            }
                        }
                    } else if watching.movies.isLoading {
                        LoadingNote()
                    }

                    RowGroup {
                        NavigationRow(title: L("Закладки"), icon: "bookmark") { store.send(.openMine(.bookmarks)) }
                        NavigationRow(title: L("Новые серии"), icon: "bell") { store.send(.home(.seriesUpdatesTapped)) }
                    }
                }

                RowGroup {
                    NavigationRow(title: L("Загрузки"), icon: "arrow.down.circle", detail: PhoneDownloads.shared.items.isEmpty ? nil : "\(PhoneDownloads.shared.items.count)") { store.send(.openMine(.downloads)) }
                    NavigationRow(title: L("Выбери за меня"), icon: "die.face.5") { store.send(.pickForMeTapped) }
                }

                RowGroup {
                    if isLoggedIn {
                        NavigationRow(title: L("Выйти из аккаунта"), icon: "person.fill") { store.send(.routeReceived(.signOut)) }
                    } else {
                        NavigationRow(title: L("Войти"), icon: "person.fill") { store.send(.signInTapped) }
                    }
                }

                if !isLoggedIn {
                    Text(verbatim: L("С аккаунтом сайта здесь будут закладки, «Досмотреть» и новые серии — те же, что на Mac."))
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .refreshable { if isLoggedIn { watching.send(.reload) } }
        .kpHeader(L("Моё")) {
            BarButton("gearshape", L("Настройки")) { store.send(.openMine(.settings)) }
        }
        .kpPage()
        .onAppear { if isLoggedIn { watching.send(.onAppear) } }
    }
}

/// The whole of «Досмотреть», finished ones too.
struct WatchingLaterScreen: View {
    @Bindable var store: StoreOf<WatchingLaterFeature>

    @Environment(\.kpWatchHistory) private var history

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                ChipRow {
                    ForEach(WatchingLaterFeature.Filter.allCases) { filter in
                        Chip(title: filter.title, selected: filter == store.filter) {
                            store.send(.filterSelected(filter), animation: .smooth(duration: 0.25))
                        }
                    }
                }

                if store.movies.data != nil {
                    let movies = store.filtered
                    if movies.isEmpty {
                        EmptyNote(text: L("Здесь пока пусто"), icon: "clock")
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                        ForEach(movies) { movie in
                            ContinueCard(movie: movie) {
                                store.send(.switchWatched(movie))
                            } remove: {
                                store.send(.remove(movie))
                            }
                        }
                    }
                    .padding(.horizontal, KP.gutter)
                } else if let error = store.movies.error {
                    ErrorNote(error: error) { store.send(.reload) }
                } else {
                    LoadingNote()
                }
            }
            .padding(.vertical, 12)
        }
        .refreshable { store.send(.reload) }
        .kpPage()
        .navigationTitle(L("Досмотреть"))
        .toolbarTitleDisplayMode(.inline)
        .onAppear { store.send(.onAppear) }
        .onChange(of: history, initial: true) { store.send(.historyChanged(history)) }
        .alert($store.scope(state: \.alert, action: \.alert))
    }
}

/// The site's bookmark folders as capsules, the chosen one's titles under them.
struct BookmarksScreen: View {
    @Bindable var store: StoreOf<BookmarksFeature>

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if let folders = store.bookmarks.data {
                    if folders.isEmpty {
                        EmptyNote(text: L("Папок пока нет — создайте первую"), icon: "bookmark")
                    } else {
                        ChipRow {
                            ForEach(folders) { chip($0) }
                        }
                        titles
                    }
                } else if let error = store.bookmarks.error {
                    ErrorNote(error: error) { store.send(.reloadBookmarks(reset: false)) }
                } else {
                    LoadingNote()
                }
            }
            .padding(.vertical, 12)
        }
        .kpPage()
        .navigationTitle(L("Закладки"))
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                BarButton("folder.badge.plus", L("Новая папка")) { store.send(.createTapped) }
            }
            .sharedBackgroundVisibility(.hidden)
        }
        .onAppear { store.send(.onAppear) }
        .onChange(of: store.bookmarks.data?.map(\.bookmarkId), initial: true) { _, ids in
            if store.selectedBookmark == nil, let first = ids?.first { store.selectedBookmark = first }
        }
        .sheet(item: $store.scope(state: \.destination?.createBookmark, action: \.destination.createBookmark)) { NewFolderView(store: $0) }
        .alert($store.scope(state: \.alert, action: \.alert))
    }

    private func chip(_ folder: Bookmark) -> some View {
        let title: String = "\(folder.name)  \(folder.count)"
        let selected: Bool = folder.bookmarkId == store.selectedBookmark
        return Chip(title: title, selected: selected) {
            store.selectedBookmark = folder.bookmarkId
        }
        .contextMenu {
            Button(L("Удалить папку"), image: .hi("trash"), role: .destructive) { store.send(.deleteBookmark(folder)) }
        }
    }

    @ViewBuilder
    private var titles: some View {
        if let movies = store.movies.data {
            if movies.isEmpty {
                EmptyNote(text: L("В этой папке пока пусто"), icon: "bookmark")
            } else {
                MovieGrid(movies: movies) {} onEnd: {
                    if store.paginationState == .idle { store.send(.loadMore) }
                }
            }
        } else if let error = store.movies.error {
            ErrorNote(error: error) { store.send(.reloadMovies) }
        } else {
            LoadingNote()
        }
    }
}

struct NewFolderView: View {
    @Bindable var store: StoreOf<CreateBookmarkFeature>
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            Form {
                TextField(L("Название папки"), text: $store.name)
                    .focused($focused)
                    .onSubmit { store.send(.submit) }
                    .listRowBackground(KP.surface)
                if let error = store.status.error {
                    Text(verbatim: error.kpMessage)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(KP.bg)
            .navigationTitle(L("Новая папка"))
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    if store.status.isLoading {
                        ProgressView()
                    } else {
                        Button(L("Создать")) { store.send(.submit) }.disabled(!store.canSubmit)
                    }
                }
            }
        }
        .presentationDetents([.height(240)])
        .onAppear { focused = true }
    }
}

/// «Новые серии»: what came out, day by day, the followed series first.
struct UpdatesView: View {
    let store: StoreOf<SeriesUpdatesFeature>
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if let groups = store.seriesUpdates.data {
                    if groups.isEmpty {
                        EmptyNote(text: L("Пока ничего нового"), icon: "bell.slash")
                    } else {
                        List {
                            ForEach(groups) { group in
                                Section(group.date) {
                                    ForEach(Self.sorted(group)) { row($0) }
                                }
                            }
                            .listRowBackground(KP.surface)
                        }
                        .scrollContentBackground(.hidden)
                    }
                } else if let error = store.seriesUpdates.error {
                    ErrorNote(error: error) { store.send(.reload) }
                } else {
                    LoadingNote()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(KP.bg)
            .navigationTitle(L("Новые серии"))
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    BarButton("xmark", L("Закрыть")) { dismiss() }
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
        .onAppear { store.send(.reload) }
    }

    /// «5 сезон · 8 серия».
    private static func place(_ item: SeriesUpdateItem) -> String {
        let season: String = item.season.trimmingCharacters(in: CharacterSet(charactersIn: "() "))
        let parts: [String] = [season, item.releasedEpisode]
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// The followed series first.
    private static func sorted(_ group: SeriesUpdateGroup) -> [SeriesUpdateItem] {
        let followed: [SeriesUpdateItem] = group.releasedEpisodes.filter { $0.tracked }
        let others: [SeriesUpdateItem] = group.releasedEpisodes.filter { !$0.tracked }
        return followed + others
    }

    private func row(_ item: SeriesUpdateItem) -> some View {
        Button {
            store.send(.movieTapped(MovieSimple(movieId: item.seriesId, name: item.seriesName)))
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: item.seriesName).fontWeight(item.tracked ? .semibold : .regular)
                    Text(verbatim: Self.place(item))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if item.tracked {
                    Circle().fill(.blue).frame(width: 8, height: 8).accessibilityLabel(L("Вы следите"))
                }
            }
            .foregroundStyle(.white)
            .contentShape(Rectangle())
        }
    }
}

/// «Выбери за меня»: one title for right now, words to steer it, «Другое» to move on.
struct PickView: View {
    @Bindable var store: StoreOf<PickForMeFeature>
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    if let title = store.main {
                        Button { store.send(.open(title.id)) } label: {
                            PosterCard(poster: title.poster, width: 210)
                        }
                        .buttonStyle(.plain)

                        VStack(spacing: 6) {
                            Text(verbatim: title.name)
                                .font(.system(size: 26, weight: .bold))
                                .multilineTextAlignment(.center)
                            Text(verbatim: title.recFacts.joined(separator: " · "))
                                .font(.system(size: 14))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            if let reason = store.result?.main?.reason.long, !reason.isEmpty {
                                Text(verbatim: reason)
                                    .font(.system(size: 14))
                                    .multilineTextAlignment(.center)
                                    .padding(.top, 2)
                            }
                        }
                        .padding(.horizontal, KP.gutter)

                        VStack(spacing: 10) {
                            Button { store.send(.watch(title.id)) } label: { PrimaryLabel(title: L("Смотреть")) }
                                .buttonStyle(.plain)
                            HStack(spacing: 10) {
                                secondary(L("Другое")) { store.send(.other) }
                                secondary(L("Уже смотрел")) { store.send(.alreadySeen) }
                                secondary(L("Не моё")) { store.send(.notMe) }
                            }
                        }
                        .padding(.horizontal, KP.gutter)
                    } else if store.isPicking || store.result == nil {
                        LoadingNote()
                    } else {
                        EmptyNote(text: L("Ничего не подобралось. Попробуйте другие слова."), icon: "die.face.5")
                    }

                    if let note = store.note {
                        Text(verbatim: note)
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, KP.gutter)
                    }

                    if !store.chips.isEmpty {
                        ChipRow {
                            ForEach(store.chips) { chip in
                                Chip(title: "\(chip.label)  ×") { store.send(.removeChip(chip)) }
                            }
                        }
                    }
                }
                .padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaBar(edge: .bottom) {
                TextField(L("Что хочется? Например, лёгкая комедия"), text: $store.text)
                    .submitLabel(.send)
                    .onSubmit { store.send(.submit) }
                    .padding(.horizontal, 18)
                    .frame(height: 50)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .padding(.horizontal, KP.gutter)
                    .padding(.bottom, 8)
            }
            .background(KP.bg)
            .navigationTitle(L("Выбери за меня"))
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    BarButton("xmark", L("Закрыть")) { dismiss() }
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
        .onAppear { store.send(.onAppear) }
    }

    private func secondary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(verbatim: title)
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
    }
}
