import Foundation

extension MovieDetailed {
    /// «2024 · США, Великобритания · Драма, Триллер · 2 ч 4 мин · 16+».
    var heroFacts: [String] {
        var facts: [String] = []
        if let year = displayYear { facts.append(year) }
        if let countries, !countries.isEmpty { facts.append(countries.prefix(2).map(\.name).joined(separator: ", ")) }
        if let genres, !genres.isEmpty { facts.append(genres.prefix(2).map(\.name).joined(separator: ", ")) }
        if let duration, duration > 0 {
            facts.append(duration >= 60 ? L("\(duration / 60) ч \(duration % 60) мин") : L("\(duration) мин"))
        }
        if let ageRestriction, !ageRestriction.isEmpty { facts.append(ageRestriction) }
        return facts
    }

    /// The year, from «Год» or, for a film that has only a release date, from that date.
    var displayYear: String? {
        if let year, !year.isEmpty { return year }
        guard let releaseDate, let range = releaseDate.range(of: "(19|20)\\d\\d", options: .regularExpression) else { return nil }
        return String(releaseDate[range])
    }

    var heroRatings: [(source: String, value: String)] {
        var ratings: [(source: String, value: String)] = []
        if let imdbRating { ratings.append(("IMDb", KP.ratingText(imdbRating.value))) }
        if let kpRating { ratings.append((L("КП"), KP.ratingText(kpRating.value))) }
        if ratings.isEmpty, let rating { ratings.append((L("Сайт"), KP.ratingText(rating))) }
        return ratings
    }
}
