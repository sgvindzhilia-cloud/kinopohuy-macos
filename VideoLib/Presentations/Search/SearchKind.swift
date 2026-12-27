import Foundation

/// The search's filter: by the kind the site marks on each poster.
enum SearchKind: CaseIterable {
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
