import Foundation

extension MovieWatchLater {
    /// A fresh copy of the list with the ids the titles had in `old`: each fetch makes new ones, which would redraw
    /// every card and lose a row's scroll position although nothing changed.
    static func keepingIds(_ movies: [MovieWatchLater], from old: [MovieWatchLater]) -> [MovieWatchLater] {
        guard !old.isEmpty else { return movies }
        let ids = Dictionary(old.map { ($0.watchLaterId, $0.id) }, uniquingKeysWith: { first, _ in first })
        var used: Set<UUID> = []
        return movies.map { movie in
            guard let id = ids[movie.watchLaterId], used.insert(id).inserted else { return movie }
            return MovieWatchLater(
                watchLaterId: movie.watchLaterId, name: movie.name, cover: movie.cover, details: movie.details,
                watchingInfo: movie.watchingInfo, date: movie.date, buttonText: movie.buttonText, dataId: movie.dataId,
                watched: movie.watched, id: id
            )
        }
    }

    /// The title as a link target (its page, or straight into the player).
    var simple: MovieSimple {
        MovieSimple(movieId: watchLaterId, name: name, poster: cover)
    }

    /// The season and episode in «1 сезон 7 серия (Дубляж)»: the site's numbers, as the player saves them. nil for a film.
    var place: (season: String, episode: String)? {
        guard let match = watchingInfo.range(of: "(\\d+)\\s*сезон\\s*(\\d+)\\s*серия", options: .regularExpression) else { return nil }
        let numbers = watchingInfo[match].split(whereSeparator: { !$0.isNumber }).map(String.init)
        return numbers.count >= 2 ? (numbers[0], numbers[1]) : nil
    }

    /// «смотреть ещё 12 серий в 2 сезоне» → «Ещё 12 серий».
    var episodesLeft: String? {
        guard let text = buttonText,
              let match = text.range(of: "ещ[её]\\s+\\d+\\s+\\S+", options: [.regularExpression, .caseInsensitive])
        else { return nil }
        let words = text[match].split(whereSeparator: \.isWhitespace).dropFirst()
        return ([L("Ещё")] + words.map(String.init)).joined(separator: " ")
    }

    /// «(2017-2021, проект завершен)» → «2017–2021», «(2011 - ...)» → «2011–…».
    var years: String {
        details
            .replacingOccurrences(of: "[()]", with: "", options: .regularExpression)
            .replacingOccurrences(of: ",\\s*проект завершен", with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "\\s*-\\s*\\.\\.\\.", with: "–…", options: .regularExpression)
            .replacingOccurrences(of: "\\s*-\\s*", with: "–", options: .regularExpression)
            .trim()
    }

    /// A series: it has a season in «where you are», or its years are still open («2011–…»).
    var isSeries: Bool {
        watchingInfo.contains("сезон") || details.contains("...") || details.contains("–…")
    }

    /// «1 сезон 7 серия (Дубляж)» → season 1, episode 7.
    var watchingEpisode: (season: Int, episode: Int)? {
        guard let match = watchingInfo.range(of: "\\d+\\s*сезон\\s*\\d+\\s*серия", options: .regularExpression) else { return nil }
        let numbers = watchingInfo[match].split { !$0.isNumber }.compactMap { Int($0) }
        guard numbers.count == 2 else { return nil }
        return (numbers[0], numbers[1])
    }
}
