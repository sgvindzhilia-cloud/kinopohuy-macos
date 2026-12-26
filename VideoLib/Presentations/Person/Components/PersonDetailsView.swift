import Defaults
import SwiftUI

/// A person: their photo, name and facts, then their titles by role, each a row.
struct PersonDetailsView: View {
    private let details: PersonDetailed
    private let shareId: String

    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.kpMetrics) private var metrics
    @Default(.mirror) private var mirror

    init(details: PersonDetailed, shareId: String) {
        self.details = details
        self.shareId = shareId
    }

    private var facts: [(String, String)] {
        [
            (L("Карьера"), details.career),
            (L("Дата рождения"), details.birthDate),
            (L("Место рождения"), details.birthPlace),
            (L("Дата смерти"), details.deathDate),
            (L("Место смерти"), details.deathPlace),
            (L("Рост"), details.height),
        ].compactMap { label, value in value.flatMap { $0.isEmpty ? nil : (label, $0) } }
    }

    private var rows: [(String, [MovieSimple])] {
        [
            (L("Актёр"), details.actorMovies),
            (L("Актриса"), details.actressMovies),
            (L("Режиссёр"), details.directorMovies),
            (L("Сценарист"), details.screenwriterMovies),
            (L("Продюсер"), details.producerMovies),
            (L("Оператор"), details.operatorMovies),
            (L("Монтажёр"), details.editorMovies),
            (L("Художник"), details.artistMovies),
            (L("Композитор"), details.composerMovies),
        ].compactMap { title, movies in movies.flatMap { $0.isEmpty ? nil : (title, $0) } }
    }

    var body: some View {
        // No picture-backed banner here: a smaller photo and name, so the first row of titles is in view.
        let photo = metrics.compact ? CGSize(width: 172, height: 258) : CGSize(width: 200, height: 300)
        VStack(alignment: .leading, spacing: metrics.sectionGap) {
            HStack(alignment: .bottom, spacing: 28) {
                Button {
                    if let url = URL(string: details.hphoto) ?? URL(string: details.photo) {
                        dismissWindow(id: Windows.imageViewer.id)
                        openWindow(id: Windows.imageViewer.id, value: url)
                    }
                } label: {
                    KPRemoteImage(url: details.hphoto, fallback: details.photo)
                        .frame(width: photo.width, height: photo.height)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: metrics.compact ? 14 : 16) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(verbatim: details.nameRu)
                            .font(KP.font(metrics.displayLong, .heavy))
                            .tracking(metrics.compact ? -0.5 : -0.6)
                            .foregroundStyle(KP.fg)
                            .textSelection(.enabled)
                        if let original = details.nameOrig, !original.isEmpty {
                            Text(verbatim: original)
                                .font(KP.font(metrics.compact ? 15 : 16, .medium))
                                .foregroundStyle(KP.fg55)
                                .textSelection(.enabled)
                        }
                    }

                    VStack(alignment: .leading, spacing: metrics.compact ? 7 : 9) {
                        ForEach(facts, id: \.0) { label, value in
                            HStack(alignment: .firstTextBaseline, spacing: 16) {
                                Text(verbatim: label)
                                    .font(KP.font(13, .medium))
                                    .foregroundStyle(KP.fg55)
                                    .frame(width: 120, alignment: .leading)
                                Text(verbatim: value)
                                    .font(KP.font(14, .medium))
                                    .foregroundStyle(KP.fg80)
                                    .lineLimit(2)
                            }
                        }
                    }

                    ShareLink(item: mirror.appending(path: shareId, directoryHint: .notDirectory)) {
                        Label(L("Поделиться"), image: "hi.square.and.arrow.up")
                    }
                    .buttonStyle(KPSecondaryButtonStyle(size: 13))
                }
                .frame(maxWidth: 680, alignment: .leading)
            }
            .kpGutter()

            ForEach(rows, id: \.0) { title, movies in
                PersonMoviesRowView(title, movies)
            }
        }
    }
}
