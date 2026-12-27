import ComposableArchitecture
import Defaults
import SwiftUI

/// The app's shell: three tabs and the search, each with its own stack of pages.
@Reducer
struct PhoneFeature {
    enum Tab: Hashable {
        case home, catalog, mine, search
    }

    @Reducer
    enum Path {
        case details(DetailsFeature)
        case list(ListFeature)
        case person(PersonFeature)
        case comments(CommentsFeature)
        case bookmarks(BookmarksFeature)
        case watchingLater(WatchingLaterFeature)
        case settings(PhoneSettingsFeature)
        case downloads(PhoneDownloadsFeature)
    }

    /// A page of «Моё».
    enum MinePage {
        case bookmarks, watchingLater, settings, downloads
    }

    @ObservableState
    struct State: Equatable {
        var tab: Tab = .home

        var homePath = StackState<Path.State>()
        var catalogPath = StackState<Path.State>()
        var minePath = StackState<Path.State>()
        var searchPath = StackState<Path.State>()

        var home = HomeFeature.State()
        var catalog = PhoneCatalogFeature.State()
        var watchingLater = WatchingLaterFeature.State()
        var search = SearchFeature.State()

        /// A title's page is on top: it has the whole screen, without the bar.
        var isFilmOpen: Bool {
            let path = switch tab {
            case .home: homePath
            case .catalog: catalogPath
            case .mine: minePath
            case .search: searchPath
            }
            if case .details = path.last { return true }
            return false
        }

        var isPremiumPresented = false
        var isSignOutPresented = false

        @Presents var signIn: SignInFeature.State?
        @Presents var pickForMe: PickForMeFeature.State?
        @Presents var alert: AlertState<Action.Alert>?
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        case homePath(StackActionOf<Path>)
        case catalogPath(StackActionOf<Path>)
        case minePath(StackActionOf<Path>)
        case searchPath(StackActionOf<Path>)
        case home(HomeFeature.Action)
        case catalog(PhoneCatalogFeature.Action)
        case watchingLater(WatchingLaterFeature.Action)
        case search(SearchFeature.Action)
        case appLaunched
        case siteAddressChanged
        case loggedInChanged(Bool)
        case routeReceived(AppRoute)
        /// Opens a title, list or person in the tab on screen.
        case push(Destinations)
        case openMine(MinePage)
        /// The open section pressed again: its first page.
        case backToRoot
        case signInTapped
        case pickForMeTapped
        case signOutConfirmed
        case loggedOut(Result<Bool, any Error>)
        case signIn(PresentationAction<SignInFeature.Action>)
        case pickForMe(PresentationAction<PickForMeFeature.Action>)
        case alert(PresentationAction<Alert>)

        enum Alert: Equatable {}
    }

    @Dependency(\.appRouter) private var appRouter
    @Dependency(\.getVersionUseCase) private var getVersionUseCase
    @Dependency(\.logoutUseCase) private var logoutUseCase
    @Dependency(\.recommender) private var recommender

    var body: some ReducerOf<Self> {
        BindingReducer()

        Scope(state: \.home, action: \.home) { HomeFeature() }
        Scope(state: \.catalog, action: \.catalog) { PhoneCatalogFeature() }
        Scope(state: \.watchingLater, action: \.watchingLater) { WatchingLaterFeature() }
        Scope(state: \.search, action: \.search) { SearchFeature() }

        navigation

        Reduce { state, action in
            switch action {
            case .appLaunched:
                return .merge(
                    .run { send in
                        for await route in appRouter.routes() {
                            await send(.routeReceived(route))
                        }
                    },
                    refreshVersion(),
                    .run { _ in await recommender.startBackground() }
                )

            case .siteAddressChanged:
                return .merge(
                    .send(.home(.reload)),
                    .send(.catalog(.reload)),
                    refreshVersion()
                )

            case let .loggedInChanged(isLoggedIn):
                state.minePath = StackState()
                if !isLoggedIn { state.watchingLater = WatchingLaterFeature.State() }

                return .merge(
                    .send(.home(.reload)),
                    isLoggedIn ? .send(.watchingLater(.reload)) : .none,
                    isLoggedIn ? .run { _ in await recommender.startBackground() } : .none
                )

            case .routeReceived(.signIn), .signInTapped:
                if state.signIn == nil { state.signIn = SignInFeature.State() }
                return .none

            case .routeReceived(.signOut):
                state.isSignOutPresented = Defaults[.isLoggedIn]
                return .none

            case .routeReceived(.premium):
                state.isPremiumPresented = true
                return .none

            case .routeReceived(.commentsRules):
                return .none

            case .pickForMeTapped, .home(.delegate(.pickForMe)):
                state.pickForMe = PickForMeFeature.State()
                return .none

            case .signOutConfirmed:
                return .run { send in
                    await send(.loggedOut(Result { try await logoutUseCase() }))
                }

            case .loggedOut(.success(true)):
                return .none

            case .loggedOut(.success(false)):
                state.alert = .error()
                return .none

            case let .loggedOut(.failure(error)):
                state.alert = .error(error)
                return .none

            default:
                return .none
            }
        }
        .forEach(\.homePath, action: \.homePath)
        .forEach(\.catalogPath, action: \.catalogPath)
        .forEach(\.minePath, action: \.minePath)
        .forEach(\.searchPath, action: \.searchPath)
        .ifLet(\.$signIn, action: \.signIn) { SignInFeature() }
        .ifLet(\.$pickForMe, action: \.pickForMe) { PickForMeFeature() }
        .ifLet(\.$alert, action: \.alert)
    }

    /// Everything that opens a page.
    private var navigation: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .push(route):
                push(Path.State(route), &state)
                return .none

            case let .home(.delegate(.push(route))):
                push(Path.State(route), &state)
                return .none

            case .backToRoot:
                switch state.tab {
                case .home: state.homePath = StackState()
                case .catalog: state.catalogPath = StackState()
                case .mine: state.minePath = StackState()
                case .search: state.searchPath = StackState()
                }
                return .none

            case .home(.delegate(.showWatchingLater)):
                push(.watchingLater(WatchingLaterFeature.State()), &state)
                return .none

            case let .openMine(page):
                switch page {
                case .bookmarks: push(.bookmarks(BookmarksFeature.State()), &state)
                case .watchingLater: push(.watchingLater(WatchingLaterFeature.State()), &state)
                case .settings: push(.settings(PhoneSettingsFeature.State()), &state)
                case .downloads: push(.downloads(PhoneDownloadsFeature.State()), &state)
                }
                return .none

            case let .pickForMe(.presented(.delegate(.watch(movie)))):
                state.pickForMe = nil
                push(Path.State(.watch(movie)), &state)
                return .none

            case let .pickForMe(.presented(.delegate(.open(movie)))):
                state.pickForMe = nil
                push(Path.State(.details(movie)), &state)
                return .none

            case let .homePath(.element(_, action)), let .catalogPath(.element(_, action)),
                 let .minePath(.element(_, action)), let .searchPath(.element(_, action)):
                if let route = action.route { push(Path.State(route), &state) }
                return .none

            default:
                return .none
            }
        }
    }

    private func push(_ page: Path.State, _ state: inout State) {
        switch state.tab {
        case .home: state.homePath.append(page)
        case .catalog: state.catalogPath.append(page)
        case .mine: state.minePath.append(page)
        case .search: state.searchPath.append(page)
        }
    }

    private func refreshVersion() -> Effect<Action> {
        .run { _ in
            guard SiteAddress.isConfigured else { return }

            Defaults[.siteAppVersion] = try await getVersionUseCase()
        } catch: { _, _ in }
    }
}

extension PhoneFeature.Path.State: Equatable {}

extension PhoneFeature.Path.State {
    init(_ route: Destinations) {
        self = switch route {
        case let .details(movie): .details(DetailsFeature.State(movie: movie))
        case let .watch(movie): .details(DetailsFeature.State(movie: movie, autoWatch: true))
        case let .country(country): .list(ListFeature.State(source: .country(country)))
        case let .category(category): .list(ListFeature.State(source: .category(category)))
        case let .genre(genre): .list(ListFeature.State(source: .genre(genre)))
        case let .collection(collection): .list(ListFeature.State(source: .collection(collection)))
        case let .customList(movies, title): .list(ListFeature.State(source: .movies(movies, title: title)))
        case let .list(list): .list(ListFeature.State(source: .list(list)))
        case let .person(person): .person(PersonFeature.State(person: person))
        case let .comments(details): .comments(CommentsFeature.State(details: details))
        }
    }
}

extension PhoneFeature.Path.Action {
    var route: Destinations? {
        switch self {
        case let .details(.delegate(.push(route))), let .comments(.delegate(.push(route))): route
        default: nil
        }
    }
}

/// The settings page keeps nothing of its own: every switch is saved as it's turned.
@Reducer
struct PhoneSettingsFeature {
    @ObservableState
    struct State: Equatable {}

    enum Action {}

    var body: some ReducerOf<Self> {
        EmptyReducer()
    }
}

/// «Загрузки» are kept by PhoneDownloads.
@Reducer
struct PhoneDownloadsFeature {
    @ObservableState
    struct State: Equatable {}

    enum Action {}

    var body: some ReducerOf<Self> {
        EmptyReducer()
    }
}

/// «Каталог»: what's new and what's popular of the chosen kind, and its genres.
@Reducer
struct PhoneCatalogFeature {
    @ObservableState
    struct State: Equatable {
        var kind = Genres.all
        var newest: DataState<[MovieSimple]> = .idle
        var popular: DataState<[MovieSimple]> = .idle
        var types: [MovieType] = []

        /// The genres of the chosen kind; the films' ones while every kind is shown.
        var genres: [MovieGenre] {
            let index = switch kind {
            case .all, .films: 0
            case .series: 1
            case .cartoons: 2
            case .anime: 3
            case .show: 4
            }
            return types.indices.contains(index) ? types[index].genres : []
        }
    }

    enum Action {
        case onAppear
        case reload
        case kindSelected(Genres)
        case newestLoaded(Result<[MovieSimple], any Error>)
        case popularLoaded(Result<[MovieSimple], any Error>)
        case typesLoaded([MovieType])
    }

    private enum CancelID { case newest, popular, types }

    @Dependency(\.getLatestNewestMoviesUseCase) private var getLatestNewestMoviesUseCase
    @Dependency(\.getPopularMoviesUseCase) private var getPopularMoviesUseCase
    @Dependency(\.categoriesUseCase) private var categoriesUseCase
    @Dependency(\.recommender) private var recommender

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                return state.newest.needsLoad || state.popular.needsLoad ? .send(.reload) : .none

            case .reload:
                return load(&state)

            case let .kindSelected(kind):
                guard kind != state.kind else { return .none }
                state.kind = kind
                return load(&state)

            case let .newestLoaded(result):
                state.newest = Self.state(result)
                return .none

            case let .popularLoaded(result):
                state.popular = Self.state(result)
                return .none

            case let .typesLoaded(types):
                state.types = types
                return .none
            }
        }
    }

    private static func state(_ result: Result<[MovieSimple], any Error>) -> DataState<[MovieSimple]> {
        switch result {
        case let .success(movies): .data(Array(movies.prefix(20)))
        case let .failure(error): .error(error)
        }
    }

    private func load(_ state: inout State) -> Effect<Action> {
        state.newest = .loading
        state.popular = .loading
        let genre = state.kind.genreCode

        return .merge(
            .run { send in
                let result = await Result { try await getLatestNewestMoviesUseCase(page: 1, genre: genre) }
                await send(.newestLoaded(result), animation: .smooth(duration: 0.3))
                if case let .success(cards) = result { await recommender.captureCards(cards, nil) }
            }
            .cancellable(id: CancelID.newest, cancelInFlight: true),
            .run { send in
                let result = await Result { try await getPopularMoviesUseCase(page: 1, genre: genre) }
                await send(.popularLoaded(result), animation: .smooth(duration: 0.3))
                if case let .success(cards) = result { await recommender.captureCards(cards, nil) }
            }
            .cancellable(id: CancelID.popular, cancelInFlight: true),
            state.types.isEmpty ? .run { send in
                guard let types = try? await categoriesUseCase() else { return }
                await send(.typesLoaded(types), animation: .smooth(duration: 0.3))
            }
            .cancellable(id: CancelID.types, cancelInFlight: true) : .none
        )
    }
}
