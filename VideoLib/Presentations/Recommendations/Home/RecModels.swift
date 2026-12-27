import Foundation
import RecommenderCore

extension TitleFeatures {
    /// The card a view opens for it (the site's path, name and poster).
    var simple: MovieSimple { MovieSimple(movieId: path, name: name, poster: poster) }

    /// The card's corner: Kinopoisk's rating, else IMDb's, else the site's, as the site's own cards show one.
    var cornerRating: Float? { (kpRating ?? imdbRating ?? siteRating).map(Float.init) }

    /// Under the card's name: «2019 · США · Комедия».
    var cardSubtitle: String? {
        let parts = [year.map { String($0) }, countries.first, genres.first].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// «2019 · 1 ч 38 мин · Комедия, Драма · 16+», or «Сериал · 3 сезона» for a series.
    var recFacts: [String] {
        var facts: [String] = []
        if let year { facts.append(String(year)) }
        if isSeries {
            if let seasons, seasons > 0 {
                facts.append(RecText.count(seasons, L("сезон"), L("сезона"), L("сезонов")))
            } else if let releasedEpisodes, releasedEpisodes > 0 {
                facts.append(RecText.count(releasedEpisodes, L("серия"), L("серии"), L("серий")))
            }
        } else if let durationMin, durationMin > 0 {
            facts.append(RecText.duration(durationMin))
        }
        if !genres.isEmpty { facts.append(genres.prefix(2).joined(separator: ", ")) }
        if let age { facts.append("\(age)+") }
        return facts
    }

    /// The ratings as the banner's chips: IMDb and Kinopoisk, the site's own when neither is known.
    var recRatings: [(source: String, value: String)] {
        var ratings: [(source: String, value: String)] = []
        if let imdbRating { ratings.append(("IMDb", KP.ratingText(Float(imdbRating)))) }
        if let kpRating { ratings.append((L("КП"), KP.ratingText(Float(kpRating)))) }
        if let rtCritic { ratings.append(("RT", "\(rtCritic) %")) }
        if ratings.isEmpty, let siteRating { ratings.append((L("Сайт"), KP.ratingText(Float(siteRating)))) }
        return ratings
    }
}

/// Russian numbers and lengths for the recommendations' lines.
enum RecText {
    /// «1 сезон», «3 сезона», «5 сезонов».
    static func count(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        let tens = n % 100
        let ones = n % 10
        let word = (11 ... 14).contains(tens) ? many : ones == 1 ? one : (2 ... 4).contains(ones) ? few : many
        return "\(n) \(word)"
    }

    /// «1 ч 38 мин», «45 мин».
    static func duration(_ minutes: Int) -> String {
        minutes >= 60 ? (minutes % 60 == 0 ? L("\(minutes / 60) ч") : L("\(minutes / 60) ч \(minutes % 60) мин")) : L("\(minutes) мин")
    }
}

/// A recommended title with what it needs to be drawn.
struct RecItem: Equatable, Identifiable {
    let rec: Recommendation
    let title: TitleFeatures

    var id: String { rec.titleId }
}

/// A personal row on Home, ready to draw.
struct RecRowModel: Equatable, Identifiable {
    let id: String
    let kind: RecRow.Kind
    let title: String
    var items: [RecItem]
}
