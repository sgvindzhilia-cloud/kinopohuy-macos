import ComposableArchitecture
import Defaults
import SQLiteData
import SwiftUI

struct RootView: View {
    @Bindable var store: StoreOf<PhoneFeature>

    @FetchAll(WatchHistory.all) private var watchHistory: [WatchHistory]
    @Default(.isLoggedIn) private var isLoggedIn
    @Default(.mirror) private var mirror
    @Default(.snowfall) private var snowfall
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        sheets
            .alert($store.scope(state: \.alert, action: \.alert))
            .alert(L("Нужен премиум на сайте"), isPresented: $store.isPremiumPresented) {
                Button(L("Понятно"), role: .cancel) {}
            } message: {
                Text(verbatim: L("Эта озвучка или качество открыты только с премиумом. Выберите другую."))
            }
            .confirmationDialog(L("Выйти из аккаунта?"), isPresented: $store.isSignOutPresented, titleVisibility: .visible) {
                Button(L("Выйти"), role: .destructive) { store.send(.signOutConfirmed) }
            }
    }

    private var sheets: some View {
        live
            .sheet(item: $store.scope(state: \.signIn, action: \.signIn)) { SignInView(store: $0) }
            .sheet(item: $store.scope(state: \.pickForMe, action: \.pickForMe)) { PickView(store: $0) }
            .sheet(item: $store.scope(state: \.home.seriesUpdates, action: \.home.seriesUpdates)) { UpdatesView(store: $0) }
            .fullScreenCover(isPresented: .constant(!SiteAddress.isConfigured(mirror))) { WelcomeView() }
    }

    private var history: KPWatchHistory {
        KPWatchHistory(byId: Dictionary(watchHistory.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last }))
    }

    private var live: some View {
        tabs
            .overlay {
                if snowfall, !reduceMotion {
                    PhoneSnowfall()
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .environment(\.push, PushAction { [store] in store.send(.push($0)) })
            .environment(\.kpWatchHistory, history)
            .task { store.send(.appLaunched) }
            #if DEBUG
            .fullScreenCover(item: .constant(PhoneDemo.player)) { PlayerScreen(data: $0) }
            #endif
            .onChange(of: isLoggedIn) { store.send(.loggedInChanged(isLoggedIn)) }
            .onChange(of: mirror) { store.send(.siteAddressChanged) }
    }

    /// Four stacks of pages; the bar under them is our own (see BottomBar), away on a title's page.
    private var tabs: some View {
        TabView(selection: $store.tab) {
            SwiftUI.Tab(L("Главная"), image: "bar.house", value: PhoneFeature.Tab.home) {
                NavigationStack(path: $store.scope(state: \.homePath, action: \.homePath)) {
                    HomeScreen(store: store.scope(state: \.home, action: \.home))
                } destination: { PageView(store: $0) }
                    .toolbarVisibility(.hidden, for: .tabBar)
            }

            SwiftUI.Tab(L("Каталог"), image: "bar.square.grid.2x2", value: PhoneFeature.Tab.catalog) {
                NavigationStack(path: $store.scope(state: \.catalogPath, action: \.catalogPath)) {
                    CatalogScreen(store: store.scope(state: \.catalog, action: \.catalog))
                } destination: { PageView(store: $0) }
                    .toolbarVisibility(.hidden, for: .tabBar)
            }

            SwiftUI.Tab(L("Моё"), image: "bar.person.fill", value: PhoneFeature.Tab.mine) {
                NavigationStack(path: $store.scope(state: \.minePath, action: \.minePath)) {
                    MineScreen(store: store)
                } destination: { PageView(store: $0) }
                    .toolbarVisibility(.hidden, for: .tabBar)
            }

            SwiftUI.Tab(L("Поиск"), image: "bar.magnifyingglass", value: PhoneFeature.Tab.search) {
                NavigationStack(path: $store.scope(state: \.searchPath, action: \.searchPath)) {
                    SearchScreen(store: store.scope(state: \.search, action: \.search))
                } destination: { PageView(store: $0) }
                    .toolbarVisibility(.hidden, for: .tabBar)
            }
        }
        .overlay(alignment: .bottom) {
            if !store.isFilmOpen {
                BottomBar(store: store)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.smooth(duration: 0.3), value: store.isFilmOpen)
    }
}

/// A page opened from a tab.
private struct PageView: View {
    let store: StoreOf<PhoneFeature.Path>

    var body: some View {
        page.toolbarVisibility(.hidden, for: .tabBar)
    }

    @ViewBuilder
    private var page: some View {
        switch store.case {
        case let .details(store): FilmScreen(store: store)
        case let .list(store): ListScreen(store: store)
        case let .person(store): PersonScreen(store: store)
        case let .comments(store): CommentsScreen(store: store)
        case let .bookmarks(store): BookmarksScreen(store: store)
        case let .watchingLater(store): WatchingLaterScreen(store: store)
        case .settings: SettingsScreen()
        case .downloads: DownloadsScreen()
        }
    }
}

/// Opens a page in the tab on screen.
struct PushAction: Sendable {
    var action: @MainActor @Sendable (Destinations) -> Void = { _ in }

    @MainActor
    func callAsFunction(_ route: Destinations) { action(route) }
}

extension EnvironmentValues {
    @Entry var push = PushAction()
}
