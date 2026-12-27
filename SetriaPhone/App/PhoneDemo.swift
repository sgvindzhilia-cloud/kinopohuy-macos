#if DEBUG
    import ComposableArchitecture
    import Foundation

    /// Debug builds only: SETRIA_DEMO=<page> opens that page with invented titles, to look at the layout without a site.
    enum PhoneDemo {
        static let page = ProcessInfo.processInfo.environment["SETRIA_DEMO"]

        static var state: PhoneFeature.State {
            var state = PhoneFeature.State()
            guard let page else { return state }

            state.home.slides = [HomeFeature.HeroSlide(details: film, kicker: "")]
            state.home.categories = .data([Category(category: .popular, title: L("Популярное"), movies: movies)])
            state.home.continueWatching = watching
            state.catalog.newest = .data(movies.reversed())
            state.catalog.popular = .data(movies)
            state.watchingLater.movies = .data(watching)
            state.search.popular = .data(movies)
            state.search.recent = ["маяк", "северный склон"]

            switch page {
            case "catalog": state.tab = .catalog
            case "mine": state.tab = .mine
            case "search": state.tab = .search
            case "settings":
                state.tab = .mine
                state.minePath.append(.settings(PhoneSettingsFeature.State()))
            case "film":
                var details = DetailsFeature.State(movie: movies[0])
                details.details = .data(film)
                state.homePath.append(.details(details))
            default: break
            }
            return state
        }

        /// One and the same each time it's asked for: a new one would open the player again.
        static let player: PlayerData? = {
            guard page == "player" else { return nil }
            let video = MovieVideo(
                videos: [.init(quality: "1080p", urls: [URL(string: "https://10.255.255.1/film.mp4")!], needAccount: false, needPremium: false)],
                subtitles: [], needPremium: false, thumbnails: nil
            )
            return PlayerData(details: film, selectedActing: actings[0], seasons: nil, selectedSeason: nil, selectedEpisode: nil, selectedQuality: "1080p", movie: video)
        }()

        private static let movies: [MovieSimple] = [
            ("Северный склон", "2026, Норвегия, Драмы"), ("Маяк", "2024, Норвегия, Триллеры"), ("Орбита", "2026, Япония, Фантастика"),
            ("Дюна сорок", "2025, Марокко, Приключения"), ("Дверь", "2026, Испания, Ужасы"), ("Город внизу", "2024, Корея, Драмы"),
            ("Соната", "2026, Австрия, Мелодрамы"), ("Хвоя", "2026, Швеция, Детективы"), ("Рейс", "2025, Чехия, Комедии"),
        ].enumerated().map { index, item in
            MovieSimple(movieId: "films/drama/\(index + 1)-demo.html", name: item.0, details: item.1)
        }

        private static let watching = [
            MovieWatchLater(watchLaterId: "series/drama/2-demo.html", name: "Маяк", cover: "", details: "(2024)", watchingInfo: "1 сезон 7 серия (Дубляж)", date: "", buttonText: nil, dataId: "2", watched: false),
            MovieWatchLater(watchLaterId: "series/drama/6-demo.html", name: "Город внизу", cover: "", details: "(2024)", watchingInfo: "3 сезон 2 серия (Дубляж)", date: "", buttonText: nil, dataId: "6", watched: false),
        ]

        private static let actings = ["Дубляж", "Оригинал"].enumerated().map { index, name in
            MovieVoiceActing(name: name, voiceId: "1", translatorId: "\(index)", isCamrip: "0", isAds: "0", isDirector: "0", isPremium: false, isSelected: index == 0, url: nil)
        }

        private static let film = MovieDetailed(
            movieId: "films/drama/1-demo.html", nameRussian: "Северный склон", nameOriginal: "Nordskråningen", hposter: "", poster: "",
            duration: 108,
            description: "Смотрительница горной станции находит дневник человека, который пропал здесь тридцать лет назад, и понимает, что последняя запись сделана вчера.",
            releaseDate: "14 ноября 2026", countries: [MovieCountry(name: "Норвегия", countryId: "n"), MovieCountry(name: "Швеция", countryId: "s")],
            ageRestriction: "16+", rated: false, imdbRating: MovieRating(value: 7.8, votesCount: "1", link: ""), kpRating: MovieRating(value: 8.1, votesCount: "1", link: ""),
            waRating: nil, genres: [MovieGenre(name: "Драмы", genreId: "d"), MovieGenre(name: "Триллеры", genreId: "t")], lists: nil, collections: nil, slogan: nil,
            schedule: nil, franchise: nil, producer: [PersonSimple(personId: "1", name: "Ларс Моэн", photo: "")],
            actors: ["Ингрид Хольм", "Эрик Валль", "Мона Линд", "Сверре Берг"].map { PersonSimple(personId: $0, name: $0, photo: "") },
            available: true, comingSoon: false, favs: "", adb: nil, type: nil, voiceActing: actings, series: nil, voiceActingRating: nil,
            watchAlsoMovies: movies, commentsCount: 12, year: "2026"
        )
    }
#endif
