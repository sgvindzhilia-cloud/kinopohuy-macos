import ComposableArchitecture
import Defaults
import SQLiteData
import SwiftUI

struct ContentView: View {
    @Bindable var store: StoreOf<AppFeature>

    @State private var pageFade = KPPageFade()
    @State private var scrollState = KPScrollState()
    @FetchAll(WatchHistory.all) private var watchHistory: [WatchHistory]

    @Default(.isLoggedIn) private var isLoggedIn
    @Default(.mirror) private var mirror
    @Default(.showLogo) private var showLogo

    @Bindable private var ui = AppUI.shared
    @State private var isOnboardingPresented = false
    @State private var isFullScreen = false

    private var visibleTabs: [Tabs] { Tabs.barOrder.filter { isLoggedIn || !$0.needAccount } }

    /// The system's split view: the glass sidebar and, beside it, the open section; a title, list or person opened from
    /// one is pushed on the shared stack.
    private var shell: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            KPSidebar(tabs: visibleTabs, selected: store.selectedTab, title: \.title, symbol: \.image, select: select, isFullScreen: isFullScreen) {
                if showLogo {
                    KPLogo(height: 18, mark: Image(.appLogo))
                        .padding(.leading, 6)
                        .padding(.bottom, 8)
                }
            } tools: {
                sidebarTools
            } account: {
                sidebarAccount
            }
            .frame(minWidth: 240)
            .background(KPSidebarWidth(width: 250))
            .navigationSplitViewColumnWidth(min: 250, ideal: 250, max: 320)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            pages
        }
        .background(KPToolbarWindow())
        // In full screen the empty toolbar strip would cut the sidebar's top off: it hides, and «Назад» moves onto the page.
        .windowToolbarFullScreenVisibility(.onHover)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willEnterFullScreenNotification)) { note in
            if let window = note.object as? NSWindow, window == Windows.videolib.window { isFullScreen = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didExitFullScreenNotification)) { note in
            if let window = note.object as? NSWindow, window == Windows.videolib.window { isFullScreen = false }
        }
        .frame(minWidth: 1100, minHeight: 680)
        .kpMetricsFromWindow()
        .environment(\.kpScrollState, scrollState)
        .environment(\.kpWatchHistory, KPWatchHistory(byId: Dictionary(watchHistory.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })))
    }

    private var pages: some View {
        ZStack(alignment: .topLeading) {
            NavigationStack(path: $store.scope(state: \.path, action: \.path)) {
                root(for: store.selectedTab)
                    .id(store.selectedTab)
                    .transition(.opacity.combined(with: .scale(scale: 0.985)))
                    .kpScreenChrome()
            } destination: { store in
                PathView(store: store)
                    .kpScreenChrome()
            }
            .environment(\.kpNavigate, KPNavigateAction(id: ObjectIdentifier(pageFade)) { [store, pageFade] route in
                pageFade.run(key: route) { store.send(.pushRoute(route)) }
            })
            .onChange(of: store.pendingRoute) { _, pending in
                // A push decided by a feature (a banner's «Подробнее», a link on a title's page) goes the same way.
                guard let pending else { return }
                store.send(.pendingRouteTaken)
                pageFade.run(key: pending.route) { store.send(.pushRoute(pending.route)) }
            }

            // Pages change under this cover (see KPPageFade); the sidebar stays above it.
            KP.bg
                .opacity(pageFade.cover)
                .ignoresSafeArea()
                .allowsHitTesting(pageFade.blocking)

            if isFullScreen {
                backButton
                    .padding(.leading, KP.gutter)
                    .padding(.top, 14)
            }
        }
        .ignoresSafeArea(edges: .top)
        .background(KP.bg.ignoresSafeArea())
        .toolbar { backItem }
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
    }

    /// «Назад» in the window's toolbar; its own glass, so nothing is drawn while there's nowhere to go.
    @ToolbarContentBuilder
    private var backItem: some ToolbarContent {
        if #available(macOS 26.0, *) {
            ToolbarItem(placement: .navigation) { if !isFullScreen { backButton } }
                .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .navigation) { if !isFullScreen { backButton } }
        }
    }

    private var backButton: some View {
        KPBackButton(canGoBack: !store.path.isEmpty) {
            pageFade.run {
                if let last = store.path.ids.last { store.send(.path(.popFrom(id: last))) }
            }
        }
    }

    /// A section: switch to it, or back to its start if it's the one open.
    private func select(_ tab: Tabs) {
        if tab != store.selectedTab {
            if store.path.isEmpty {
                withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                    store.selectedTab = tab
                }
            } else {
                // Leaving an open page for another section: the same dip as going back.
                pageFade.run(key: "tab-\(tab)") { store.selectedTab = tab }
            }
        } else if !store.path.isEmpty {
            pageFade.run(key: "root") {
                if let first = store.path.ids.first { store.send(.path(.popFrom(id: first))) }
            }
        }
    }

    /// At the sidebar's foot, as in the TV app: the account, or «Войти».
    @ViewBuilder
    private var sidebarAccount: some View {
        if isLoggedIn {
            Menu {
                Button(L("Выйти из аккаунта")) {
                    store.isSignOutPresented = true
                }
            } label: {
                Label(L("Профиль"), image: "hi.person.fill")
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(KPSidebarRowStyle())
            .help(L("Аккаунт"))
        } else {
            Button {
                store.send(.signInTapped)
            } label: {
                Label(L("Войти"), image: "hi.person.fill")
            }
            .buttonStyle(KPSidebarRowStyle())
        }
    }

    @ViewBuilder
    private var sidebarTools: some View {
        Button {
            store.send(.pickForMeTapped(focusText: false))
        } label: {
            Label(L("Выбери за меня"), image: "hi.die.face.5")
        }
        .buttonStyle(KPSidebarRowStyle())
        .help(L("Выбери за меня (⌘J)"))

        Button {
            store.send(.home(.seriesUpdatesTapped))
        } label: {
            Label(L("Новые серии"), image: "hi.bell")
        }
        .buttonStyle(KPSidebarRowStyle())

        SettingsLink {
            Label(L("Настройки"), image: "hi.gearshape")
        }
        .buttonStyle(KPSidebarRowStyle())
    }

    var body: some View {
        shell
        .onChange(of: isLoggedIn) {
            store.send(.loggedInChanged(isLoggedIn))
        }
        .sheet(item: $store.scope(state: \.destination?.signIn, action: \.destination.signIn)) { store in
            SignInSheetView(store: store)
        }
        .sheet(item: $store.scope(state: \.destination?.signUp, action: \.destination.signUp)) { store in
            SignUpSheetView(store: store)
        }
        .sheet(item: $store.scope(state: \.destination?.restore, action: \.destination.restore)) { store in
            RestoreSheetView(store: store)
        }
        .confirmationDialog("key.sign_out.label", isPresented: $store.isSignOutPresented) {
            Button(role: .destructive) {
                store.send(.signOutConfirmed)
            } label: {
                Text("key.yes")
            }
        } message: {
            Text("key.sign_out.q")
        }
        .dialogSeverity(.critical)
        .alert($store.scope(state: \.alert, action: \.alert))
        .confirmationDialog("key.premium_content", isPresented: $store.isPremiumPresented) {
            Link("key.buy", destination: mirror.appending(path: "payments", directoryHint: .notDirectory))
        } message: {
            Text("key.premium.description")
        }
        .sheet(item: $store.scope(state: \.home.seriesUpdates, action: \.home.seriesUpdates)) { store in
            SeriesUpdatesSheetView(store: store)
        }
        .sheet(item: $store.scope(state: \.pickForMe, action: \.pickForMe)) { store in
            PickForMeView(store: store)
        }
        .sheet(isPresented: $store.isCommentsRulesPresented) {
            CommentsRulesSheetView()
        }
        .sheet(isPresented: $isOnboardingPresented) {
            OnboardingView { signIn in
                isOnboardingPresented = false

                if signIn {
                    Task {
                        // After the first-run sheet has gone: one sheet at a time.
                        try? await Task.sleep(for: .milliseconds(450))
                        store.send(.signInTapped)
                    }
                }
            }
        }
        .sheet(isPresented: $ui.isDisclaimerPresented) {
            DisclaimerSheetView()
        }
        .task {
            // A fresh install, or one still without the site's address: the first-run screen, once the window is up.
            guard !SiteAddress.isConfigured(mirror) else { return }

            try? await Task.sleep(for: .milliseconds(350))
            isOnboardingPresented = true
        }
        .onChange(of: mirror) { _, newMirror in
            store.send(.siteAddressChanged)

            if !SiteAddress.isConfigured(newMirror) {
                isOnboardingPresented = true
            }
        }
    }

    @ViewBuilder
    private func root(for tab: Tabs) -> some View {
        switch tab {
        case .home:
            HomeView(store: store.scope(state: \.home, action: \.home))
        case .newReleases:
            ListView(store: store.scope(state: \.newReleases, action: \.newReleases))
        case .search:
            SearchView(store: store.scope(state: \.search, action: \.search))
        case .categories:
            CategoriesView(store: store.scope(state: \.categories, action: \.categories))
        case .collections:
            CollectionsView(store: store.scope(state: \.collections, action: \.collections))
        case .watchingLater:
            WatchingLaterView(store: store.scope(state: \.watchingLater, action: \.watchingLater))
        case .bookmarks:
            BookmarksView(store: store.scope(state: \.bookmarks, action: \.bookmarks))
        }
    }
}

private struct PathView: View {
    let store: StoreOf<AppFeature.Path>

    var body: some View {
        Group {
            switch store.case {
            case let .details(store):
                DetailsView(store: store)
            case let .list(store):
                ListView(store: store)
            case let .person(store):
                PersonView(store: store)
            case let .comments(store):
                CommentsView(store: store)
            }
        }
    }
}
