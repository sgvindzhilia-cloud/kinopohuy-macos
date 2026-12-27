import AVKit
import ComposableArchitecture
import Defaults
import SwiftUI

/// A title's page: its picture and name, «Смотреть», the voice-over and trailer, what to do with it, the episodes, the
/// cast, the facts and what's like it.
struct FilmScreen: View {
    @Bindable var store: StoreOf<DetailsFeature>

    @Environment(\.push) private var push
    @Environment(\.dismiss) private var dismiss
    @Default(.isLoggedIn) private var isLoggedIn
    @Default(.mirror) private var mirror

    @State private var playing: PlayerData?
    /// «Смотреть» or an episode was pressed before its stream was in: play once it is.
    @State private var pendingPlay = false
    @State private var isPremiumOnly = false
    @State private var isTextOpen = false

    private var details: MovieDetailed? { store.details.data }

    var body: some View {
        page
            .fullScreenCover(item: $playing, onDismiss: refreshPositions) { PlayerScreen(data: $0) }
            .sheet(item: $store.scope(state: \.destination?.bookmarks, action: \.destination.bookmarks)) { FoldersView(store: $0) }
            .sheet(item: $store.scope(state: \.destination?.createBookmark, action: \.destination.createBookmark)) { NewFolderView(store: $0) }
            .sheet(isPresented: Binding { store.trailerStream != nil } set: { if !$0 { store.trailerStream = nil } }) {
                if let url = store.trailerStream { TrailerView(url: url) }
            }
            .alert($store.scope(state: \.alert, action: \.alert))
            .alert(L("Нужен премиум на сайте"), isPresented: $isPremiumOnly) {
                Button(L("Понятно"), role: .cancel) {}
            } message: {
                Text(verbatim: L("Эта озвучка или качество открыты только с премиумом. Выберите другую."))
            }
    }

    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(spacing: 0) {
                    HeroPicture(url: details.map { $0.hposter.isEmpty ? $0.poster : $0.hposter } ?? "", small: store.poster ?? details?.poster, height: 440)
                        .overlay(alignment: .bottom) { heading }
                    actions
                        .padding(.horizontal, KP.gutter)
                        .padding(.top, 16)
                }

                if let details {
                    sections(details)
                } else if store.details.error == nil {
                    LoadingNote()
                }
            }
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .ignoresSafeArea(edges: .top)
        .kpTopShade()
        .overlay {
            if let error = store.details.error {
                ErrorNote(error: error) { store.send(.reload) }
            }
        }
        .kpPage(fade: false)
        .toolbarVisibility(.hidden, for: .tabBar)
        .overlay(alignment: .top) { buttons }
        // No bar of any kind over the picture: only the two circles.
        .toolbarVisibility(.hidden, for: .navigationBar)
        .background { SwipeBack() }
        .onAppear {
            store.send(.onAppear)
            store.send(.feedback(.onAppear))
            refreshPositions()
        }
        .onChange(of: readiness, initial: true) { startIfReady() }
    }

    /// Back and share, on the picture itself.
    private var buttons: some View {
        HStack {
            BarButton("chevron.left", L("Назад")) { dismiss() }
            Spacer()
            ShareLink(item: mirror.appending(path: store.id, directoryHint: .notDirectory)) {
                BarIcon(name: "square.and.arrow.up")
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Поделиться"))
        }
        .padding(.horizontal, KP.gutter)
        .frame(height: 56)
    }

    // MARK: - Heading

    private var heading: some View {
        VStack(spacing: 6) {
            Text(verbatim: details?.nameRussian ?? store.title ?? "")
                .font(.system(size: 32, weight: .bold))
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .minimumScaleFactor(0.6)
            if let original = details?.nameOriginal, !original.isEmpty {
                Text(verbatim: original)
                    .font(.system(size: 14))
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            if let details {
                HStack(spacing: 8) {
                    ForEach(details.heroRatings, id: \.source) { rating in
                        HStack(spacing: 4) {
                            Text(verbatim: rating.source)
                            Text(verbatim: rating.value).fontWeight(.bold)
                        }
                        .font(.system(size: 13))
                        .padding(.horizontal, 7)
                        .frame(height: 24)
                        .background(.white.opacity(0.16), in: .rect(cornerRadius: 7, style: .continuous))
                    }
                    Text(verbatim: facts(details))
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .padding(.top, 4)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, KP.gutter)
    }

    /// «2026 · 1 ч 48 мин · 16+».
    private func facts(_ details: MovieDetailed) -> String {
        var facts: [String] = []
        if let year = details.displayYear { facts.append(year) }
        if let duration = details.duration, duration > 0 { facts.append(RecText.duration(duration)) }
        if let age = details.ageRestriction, !age.isEmpty { facts.append(age) }
        return facts.joined(separator: " · ")
    }

    // MARK: - Buttons

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: 10) {
            if let details, !details.available {
                Text(verbatim: details.comingSoon ? L("Скоро на сайте") : L("Пока недоступно"))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(KP.surface, in: .capsule)
            } else {
                Button { play() } label: {
                    PrimaryLabel(title: playTitle, loading: pendingPlay || (details != nil && store.autoWatch))
                }
                .buttonStyle(.plain)
                .disabled(details == nil)
                .opacity(details == nil ? 0.5 : 1)

                if store.selection?.resumePosition != nil {
                    Button { play(startOver: true) } label: {
                        glassLabel(L("С начала"), icon: "arrow.counterclockwise")
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .capsule)
                }
            }

            if let details {
                HStack(spacing: 10) {
                    if (details.voiceActing?.count ?? 0) > 1 { voices(details) }
                    if store.trailer != nil || store.trailerSearching {
                        Button { store.send(.trailerTapped) } label: { glassLabel(L("Трейлер"), icon: "film") }
                            .buttonStyle(.plain)
                            .glassEffect(.regular.interactive(), in: .capsule)
                            .disabled(store.trailer == nil)
                            .opacity(store.trailer == nil ? 0.5 : 1)
                    }
                }

                tools(details)
            }
        }
        .animation(.smooth(duration: 0.3), value: details != nil)
    }

    private func glassLabel(_ title: String, icon: String) -> some View {
        HStack(spacing: 8) {
            Picto(name: icon, size: 17 * 1.2)
            Text(verbatim: title).font(.system(size: 16, weight: .semibold)).lineLimit(1)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .frame(height: 48)
        .contentShape(Capsule())
    }

    private func voices(_ details: MovieDetailed) -> some View {
        let actings = store.selection?.details?.voiceActing ?? details.voiceActing ?? []
        let selected = store.selection?.selectedActing
        return Menu {
            Picker(L("Озвучка"), selection: Binding {
                selected?.translatorId ?? ""
            } set: { id in
                guard let acting = actings.first(where: { $0.translatorId == id }) else { return }
                store.send(.selection(.binding(.set(\.selectedActing, acting))))
            }) {
                ForEach(actings) { acting in
                    Text(verbatim: acting.name).tag(acting.translatorId)
                }
            }
        } label: {
            HStack(spacing: 8) {
                Picto(name: "waveform", size: 17 * 1.2)
                Text(verbatim: selected?.name ?? L("Озвучка"))
                    .font(.system(size: 16, weight: .semibold))
                    .lineLimit(1)
                Spacer(minLength: 2)
                Picto(name: "chevron.down", size: 12 * 1.2)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .disabled(store.selection?.details == nil)
    }

    /// Like and dislike together in one capsule; the bookmark and the reviews in circles of their own.
    private func tools(_ details: MovieDetailed) -> some View {
        let level: TasteLevel? = store.feedback.level
        let liked: Bool = level == .like || level == .love
        let disliked: Bool = level == .notForMe
        let saved: Bool = store.isBookmarked == true
        return HStack(spacing: 10) {
            HStack(spacing: 0) {
                tool(liked ? "hand.thumbsup.fill" : "hand.thumbsup", L("Нравится")) {
                    store.send(.feedback(.levelTapped(level == .love ? .love : .like)), animation: .snappy)
                }
                tool(disliked ? "hand.thumbsdown.fill" : "hand.thumbsdown", L("Не нравится")) {
                    store.send(.feedback(.levelTapped(.notForMe)), animation: .snappy)
                }
            }
            .glassEffect(.regular.interactive(), in: .capsule)

            if details.available, store.selection != nil { downloadButton(details) }

            if isLoggedIn {
                tool(saved ? "bookmark.fill" : "bookmark", L("Закладки")) { store.send(.bookmarksTapped) }
                    .frame(width: 50)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
            tool("bubble.left.and.bubble.right", L("Отзывы")) { store.send(.push(.comments(details))) }
                .frame(width: 50)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .frame(height: 50)
    }

    // MARK: - Downloading

    private var downloadId: String {
        PhoneDownloads.id(store.movieId, store.selection?.selectedSeason, store.selection?.selectedEpisode)
    }

    /// In its own circle: what to download, how far it is, or the file that's already here.
    private func downloadButton(_ details: MovieDetailed) -> some View {
        let item = PhoneDownloads.shared.item(downloadId)
        return Menu {
            downloadMenu(item)
        } label: {
            DownloadFace(item: item)
                .frame(width: 50, height: 50)
                .contentShape(Circle())
                .glassEffect(.regular.interactive(), in: .circle)
                .fixedSize()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L("Скачать"))
    }

    @ViewBuilder
    private func downloadMenu(_ item: PhoneDownloads.Item?) -> some View {
        if let item {
            switch item.phase {
            case .done:
                Button(L("Смотреть без интернета"), image: .hi("play.fill")) { OfflinePlayer.play(item) }
                Button(L("Удалить с айфона"), image: .hi("trash"), role: .destructive) { PhoneDownloads.shared.remove(item.id) }
            case .failed:
                Button(L("Скачать ещё раз"), image: .hi("arrow.counterclockwise")) { PhoneDownloads.shared.retry(item.id) }
                Button(L("Отменить"), image: .hi("xmark"), role: .destructive) { PhoneDownloads.shared.remove(item.id) }
            case .queued, .downloading:
                Button(L("Отменить загрузку"), image: .hi("xmark"), role: .destructive) { PhoneDownloads.shared.remove(item.id) }
            }
        } else {
            qualities(store.selection?.selectedEpisode.map(Self.episodeName) ?? L("Качество")) { download($0) }
        }
        if store.selection?.selectedEpisode != nil {
            Menu(L("Весь сезон")) {
                qualities(L("Качество")) { download($0, season: true) }
            }
        }
    }

    private func qualities(_ title: String, action: @escaping (String) -> Void) -> some View {
        let list: [String] = store.selection?.movie?.getAvailableQualities().reversed() ?? []
        return Section(title) {
            ForEach(list, id: \.self) { quality in
                Button(quality) { action(quality) }
            }
        }
    }

    /// The voice-over chosen on the page; `season`: every episode of the season on screen.
    private func download(_ quality: String, episode: MovieEpisode? = nil, season: Bool = false) {
        guard let selection = store.selection, let details = selection.details, let acting = selection.selectedActing else { return }
        let data = DownloadData(details: details, acting: acting, season: selection.selectedSeason, episode: episode ?? selection.selectedEpisode, quality: quality)
        if season {
            PhoneDownloads.shared.addSeason(data)
        } else {
            PhoneDownloads.shared.add(data)
        }
    }

    private func tool(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Picto(name: icon, size: 24)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    // MARK: - Playing

    /// Changes whenever what «Смотреть» would start becomes ready or changes.
    private var readiness: String {
        guard let selection = store.selection else { return "" }
        return [selection.selectedActing?.translatorId, selection.selectedEpisode?.episodeId, selection.selectedQuality, selection.movie == nil ? nil : "video"]
            .map { $0 ?? "-" }
            .joined(separator: "|")
    }

    private func play(startOver: Bool = false) {
        guard let selection = store.selection else { return }
        if let data = selection.playerData(startOver: startOver) {
            open(data)
        } else {
            pendingPlay = true
            startIfReady()
        }
    }

    private func playEpisode(_ episode: MovieEpisode) {
        guard episode != store.selection?.selectedEpisode else {
            play()
            return
        }
        pendingPlay = true
        store.send(.selection(.binding(.set(\.selectedEpisode, episode))))
    }

    private func startIfReady() {
        guard pendingPlay || store.autoWatch, let selection = store.selection else { return }
        if let data = selection.playerData {
            open(data)
        } else if selection.movie?.needPremium == true {
            finishPending()
            isPremiumOnly = true
        } else if selection.isErrorPresented {
            finishPending()
        } else if selection.selectedQuality == nil, let best = selection.movie?.getAvailableQualities().last {
            store.send(.selection(.binding(.set(\.selectedQuality, best))))
        }
    }

    private func finishPending() {
        pendingPlay = false
        if store.autoWatch { store.send(.autoWatchHandled) }
    }

    private func open(_ data: PlayerData) {
        finishPending()
        playing = data
    }

    private func refreshPositions() {
        guard store.selection != nil else { return }
        store.send(.selection(.refreshPositions))
    }

    /// «Смотреть», «Продолжить с 12:34», «Продолжить · 1 сезон, 5 серия».
    private var playTitle: String {
        let selection = store.selection
        let place: String? = if let season = selection?.selectedSeason, let episode = selection?.selectedEpisode {
            "\(Self.seasonName(season)), \(Self.episodeName(episode))"
        } else {
            nil
        }
        guard let resume = selection?.resumePosition else { return place.map { L("Смотреть · \($0)") } ?? L("Смотреть") }
        return place.map { L("Продолжить · \($0)") } ?? L("Продолжить с \(PlayerFeature.clock(resume))")
    }

    static func seasonName(_ season: MovieSeason) -> String {
        season.name.first?.isNumber == true ? L("\(season.name) сезон") : season.name
    }

    static func episodeName(_ episode: MovieEpisode) -> String {
        episode.name.first?.isNumber == true ? L("\(episode.name) серия") : episode.name
    }

    // MARK: - Under the buttons

    @ViewBuilder
    private func sections(_ details: MovieDetailed) -> some View {
        if !details.description.isEmpty, details.description != "-" {
            Text(verbatim: details.description)
                .font(.system(size: 16))
                .foregroundStyle(.white.opacity(0.86))
                .lineSpacing(3)
                .lineLimit(isTextOpen ? nil : 5)
                .padding(.horizontal, KP.gutter)
                .contentShape(Rectangle())
                .onTapGesture { withAnimation(.smooth) { isTextOpen.toggle() } }
        }

        if details.series != nil { episodes(details) }

        let people = (details.producer ?? []).map { Member(person: $0, role: L("режиссёр")) } + (details.actors ?? []).map { Member(person: $0, role: nil) }
        if !people.isEmpty {
            CardRow(title: L("В ролях"), items: people, spacing: 14) { member in
                Button { push(.person(member.person)) } label: { PersonCircle(person: member.person, role: member.role) }
                    .buttonStyle(.plain)
            }
        }

        about(details)

        if let parts = details.franchise, parts.count > 1 {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: L("Франшиза")).padding(.horizontal, KP.gutter)
                RowGroup {
                    ForEach(parts) { part in franchiseRow(part) }
                }
            }
        }

        if !details.watchAlsoMovies.isEmpty {
            CardRow(title: L("Смотрите также"), items: details.watchAlsoMovies) { MovieCard(movie: $0, width: 116) }
        }
    }

    private struct Member: Identifiable {
        let person: PersonSimple
        let role: String?
        var id: UUID { person.id }
    }

    @ViewBuilder
    private func episodes(_ details: MovieDetailed) -> some View {
        if let selection = store.selection {
            let schedule = EpisodeSchedule(details.schedule)
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    SectionHeader(title: L("Серии"))
                    Spacer()
                    if let seasons = selection.seasons, seasons.count > 1 {
                        Menu {
                            Picker(L("Сезон"), selection: Binding {
                                selection.selectedSeason
                            } set: { season in
                                store.send(.selection(.binding(.set(\.selectedSeason, season))))
                            }) {
                                ForEach(seasons) { Text(verbatim: Self.seasonName($0)).tag(MovieSeason?.some($0)) }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(verbatim: selection.selectedSeason.map(Self.seasonName) ?? L("Сезон"))
                                    .font(.system(size: 15, weight: .semibold))
                                Picto(name: "chevron.down", size: 11 * 1.2)
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .frame(height: 36)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: .capsule)
                    }
                }
                .padding(.horizontal, KP.gutter)

                if let season = selection.selectedSeason {
                    ScrollViewReader { proxy in
                        ScrollView(.horizontal) {
                            LazyHStack(spacing: 10) {
                                ForEach(season.episodes) { episode in
                                    EpisodeTile(
                                        number: episode.name,
                                        name: schedule.entry(season: season.seasonId, episode: episode.episodeId)?.name,
                                        current: episode == selection.selectedEpisode,
                                        watched: selection.isWatched(season, episode),
                                        progress: selection.progress(season, episode)
                                    ) { playEpisode(episode) }
                                        .contextMenu {
                                            if let quality = selection.selectedQuality {
                                                Button(L("Скачать серию"), image: .hi("arrow.down.circle")) { download(quality, episode: episode) }
                                            }
                                        }
                                        .id(episode.id)
                                }
                            }
                        }
                        .contentMargins(.horizontal, KP.gutter, for: .scrollContent)
                        .scrollIndicators(.hidden)
                        .frame(height: 92)
                        .onChange(of: selection.selectedEpisode?.id, initial: true) { _, id in
                            if let id { proxy.scrollTo(id, anchor: .center) }
                        }
                    }
                    .id(season.id)

                    if let next = schedule.nextRelease(season: season) {
                        Label { Text(verbatim: next) } icon: { Picto(name: "calendar", size: 16) }
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, KP.gutter)
                    }
                } else if selection.error == nil {
                    ProgressView().frame(maxWidth: .infinity, minHeight: 92)
                }
            }
        }
    }

    private func about(_ details: MovieDetailed) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: details.series != nil ? L("О сериале") : L("О фильме"))
            VStack(spacing: 0) {
                if let countries = details.countries, !countries.isEmpty {
                    factRow(L("Производство"), countries.map { ($0.name, Destinations.country($0)) })
                }
                if let genres = details.genres, !genres.isEmpty {
                    factRow(L("Жанр"), genres.map { ($0.name, Destinations.genre($0)) })
                }
                if let directors = details.producer, !directors.isEmpty {
                    factRow(L("Режиссёр"), directors.prefix(2).map { ($0.name, Destinations.person($0)) })
                }
                if let date = details.releaseDate, !date.isEmpty {
                    factRow(L("Дата выхода"), [(date, nil)])
                }
                if let slogan = details.slogan, !slogan.isEmpty, slogan != "-" {
                    factRow(L("Слоган"), [(slogan, nil)])
                }
            }
        }
        .padding(.horizontal, KP.gutter)
    }

    private func factRow(_ label: String, _ values: [(String, Destinations?)]) -> some View {
        VStack(spacing: 0) {
            Divider()
            HStack(alignment: .top, spacing: 12) {
                Text(verbatim: label)
                    .foregroundStyle(.secondary)
                    .frame(width: 124, alignment: .leading)
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(values.indices, id: \.self) { index in
                        if let route = values[index].1 {
                            Button { push(route) } label: {
                                Text(verbatim: values[index].0).multilineTextAlignment(.leading).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        } else {
                            Text(verbatim: values[index].0)
                        }
                    }
                }
                .foregroundStyle(.white)
                Spacer(minLength: 0)
            }
            .font(.system(size: 15))
            .padding(.vertical, 13)
        }
    }

    private func franchiseRow(_ part: MovieFranchisePart) -> some View {
        Button {
            if !part.current, let id = part.franchiseId { push(.details(MovieSimple(movieId: id, name: part.name))) }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: part.name)
                        .font(.system(size: 16, weight: part.current ? .bold : .regular))
                        .multilineTextAlignment(.leading)
                    Text(verbatim: part.year).font(.system(size: 13)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if let rating = part.rating {
                    Text(verbatim: KP.ratingText(rating)).font(.system(size: 15)).foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(part.current || part.franchiseId == nil)
    }
}

private struct EpisodeTile: View {
    let number: String
    let name: String?
    let current: Bool
    let watched: Bool
    let progress: Double?
    let action: () -> Void

    var body: some View {
        let isNumber = number.first?.isNumber == true
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(verbatim: isNumber ? number : "")
                        .font(.system(size: 26, weight: .bold))
                    Spacer()
                    if watched { Picto(name: "checkmark.circle.fill", size: 15 * 1.2) }
                }
                Spacer(minLength: 0)
                Text(verbatim: isNumber ? name ?? L("серия") : number)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                    .opacity(0.7)
                if let progress { ProgressLine(value: progress).padding(.top, 4) }
            }
            .foregroundStyle(current ? KP.ink : .white)
            .opacity(watched && !current ? 0.45 : 1)
            .padding(12)
            .frame(width: 124, height: 92)
            .background(current ? Color.white : KP.surface, in: .rect(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isNumber ? L("\(number) серия") : number)
    }
}

struct PersonCircle: View {
    let person: PersonSimple
    var role: String?

    private var hasPhoto: Bool {
        !person.photo.isEmpty && person.photo != "null" && !person.photo.contains("nopersonphoto")
    }

    var body: some View {
        VStack(spacing: 7) {
            Circle()
                .fill(KP.surface)
                .frame(width: 74, height: 74)
                .overlay {
                    if hasPhoto {
                        Picture(url: person.photo, size: CGSize(width: 74, height: 74), clear: true)
                    } else {
                        Text(verbatim: person.name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined())
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                }
                .clipShape(Circle())
            VStack(spacing: 1) {
                Text(verbatim: person.name)
                    .font(.system(size: 12, weight: .medium))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                if let role {
                    Text(verbatim: role).font(.system(size: 11)).foregroundStyle(.secondary)
                }
            }
        }
        .foregroundStyle(.white)
        .frame(width: 84)
    }
}

/// «В закладки»: the folders with a check on each.
private struct FoldersView: View {
    @Bindable var store: StoreOf<BookmarksSheetFeature>
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let folders = store.bookmarks.data {
                    ForEach(folders) { folder in
                        Button { store.send(.toggle(folder)) } label: {
                            HStack {
                                Text(verbatim: folder.name)
                                Spacer()
                                if folder.isChecked == true {
                                    Picto(name: "checkmark", size: 20).foregroundStyle(.blue)
                                }
                            }
                            .foregroundStyle(.white)
                            .contentShape(Rectangle())
                        }
                    }
                    .listRowBackground(KP.surface)

                    Button { store.send(.createTapped) } label: {
                        Label(L("Новая папка"), image: "bar.folder.badge.plus").foregroundStyle(.white)
                    }
                    .listRowBackground(KP.surface)
                } else if let error = store.bookmarks.error {
                    ErrorNote(error: error) { store.send(.reload) }.listRowBackground(Color.clear)
                } else {
                    LoadingNote().listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(KP.bg)
            .navigationTitle(L("В закладки"))
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("Готово")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear { store.send(.onAppear) }
        .alert($store.scope(state: \.alert, action: \.alert))
    }
}

private struct TrailerView: View {
    @State private var player: AVPlayer

    init(url: URL) {
        _player = State(initialValue: AVPlayer(url: url))
    }

    var body: some View {
        VideoPlayer(player: player)
            .ignoresSafeArea()
            .background(.black)
            .onAppear {
                try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
                player.play()
            }
            .onDisappear { player.pause() }
    }
}

struct PersonScreen: View {
    let store: StoreOf<PersonFeature>

    var body: some View {
        ScrollView {
            if let person = store.details.data {
                VStack(spacing: 28) {
                    VStack(spacing: 12) {
                        Circle()
                            .fill(KP.surface)
                            .frame(width: 140, height: 140)
                            .overlay { Picture(url: person.photo, size: CGSize(width: 140, height: 210), clear: true) }
                            .clipShape(Circle())
                        Text(verbatim: person.nameRu)
                            .font(.system(size: 28, weight: .bold))
                            .multilineTextAlignment(.center)
                        Text(verbatim: [person.career, person.birthDate, person.birthPlace].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, KP.gutter)

                    ForEach(Self.roles(person), id: \.title) { role in
                        CardRow(title: role.title, items: role.movies) { MovieCard(movie: $0, width: 116) }
                    }
                }
                .padding(.vertical, 16)
            } else if let error = store.details.error {
                ErrorNote(error: error) { store.send(.reload) }
            } else {
                LoadingNote()
            }
        }
        .scrollIndicators(.hidden)
        .kpPage()
        .toolbarTitleDisplayMode(.inline)
        .onAppear { store.send(.onAppear) }
    }

    private static func roles(_ person: PersonDetailed) -> [(title: String, movies: [MovieSimple])] {
        [
            (L("Актёр"), person.actorMovies),
            (L("Актриса"), person.actressMovies),
            (L("Режиссёр"), person.directorMovies),
            (L("Сценарист"), person.screenwriterMovies),
            (L("Продюсер"), person.producerMovies),
            (L("Оператор"), person.operatorMovies),
            (L("Монтажёр"), person.editorMovies),
            (L("Художник"), person.artistMovies),
            (L("Композитор"), person.composerMovies),
        ]
        .compactMap { role in role.1.flatMap { $0.isEmpty ? nil : (title: role.0, movies: $0) } }
    }
}

/// The site's reviews, to read and like.
struct CommentsScreen: View {
    @Bindable var store: StoreOf<CommentsFeature>

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if let comments = store.comments.data {
                    if comments.isEmpty {
                        EmptyNote(text: L("Отзывов пока нет"), icon: "bubble.left.and.bubble.right")
                    }
                    ForEach(comments) { comment in
                        VStack(alignment: .leading, spacing: 14) {
                            CommentRow(comment: comment) { store.send(.likeTapped($0)) }
                            ForEach(comment.replies) { reply in
                                CommentRow(comment: reply) { store.send(.likeTapped($0)) }
                                    .padding(.leading, 20)
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(KP.surface, in: .rect(cornerRadius: 22, style: .continuous))
                        .onAppear {
                            if comment.id == comments.last?.id, store.paginationState == .idle { store.send(.loadMore) }
                        }
                    }
                } else if let error = store.comments.error {
                    ErrorNote(error: error) { store.send(.reload) }
                } else {
                    LoadingNote()
                }

                if store.paginationState == .loading { ProgressView().frame(maxWidth: .infinity) }
            }
            .padding(.horizontal, KP.gutter)
            .padding(.vertical, 12)
        }
        .kpPage()
        .navigationTitle(L("Отзывы"))
        .toolbarTitleDisplayMode(.inline)
        .onAppear { store.send(.onAppear) }
        .alert($store.scope(state: \.alert, action: \.alert))
    }
}

private struct CommentRow: View {
    let comment: Comment
    let like: (Comment) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(verbatim: comment.author).font(.system(size: 15, weight: .semibold))
                Spacer()
                Text(verbatim: comment.date).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            Text(comment.text)
                .font(.system(size: 15))
                .foregroundStyle(.white.opacity(0.88))
            Button { like(comment) } label: {
                HStack(spacing: 5) {
                    Picto(name: comment.isLiked ? "hand.thumbsup.fill" : "hand.thumbsup", size: 18)
                    if comment.likesCount > 0 { Text(verbatim: "\(comment.likesCount)") }
                }
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .frame(minHeight: 30)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Нравится"))
        }
        .foregroundStyle(.white)
    }
}
