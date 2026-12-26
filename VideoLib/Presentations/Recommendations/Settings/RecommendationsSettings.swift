import AppKit
import Defaults
import Dependencies
import RecommenderCore
import SwiftUI
import UniformTypeIdentifiers

/// Settings → «Рекомендации»: your taste as it stands (and «Уточнить вкус», «Экспорт…»), what Home's top shows, how
/// familiar or new the picks are, what never to show, what the taste is built from, the catalogue learned in the
/// background (with its live count and an honest note), and the resets. All of it stays on this Mac.
struct RecommendationsSettings: View {
    @Default(.recHeroMode) private var heroMode
    @Default(.recFamiliarity) private var familiarity
    @Default(.recExcludedKinds) private var excludedKinds
    @Default(.recExcludedGenres) private var excludedGenres
    @Default(.recMaxAge) private var maxAge
    @Default(.recAskAfterWatch) private var askAfterWatch
    @Default(.recUseLocalHistory) private var useLocalHistory
    @Default(.recUseAccountList) private var useAccountList
    @Default(.recUseBookmarks) private var useBookmarks
    @Default(.recCrawlEnabled) private var crawlEnabled
    @Default(.recCrawlDailyLimit) private var crawlDailyLimit
    @Default(.isLoggedIn) private var isLoggedIn

    @Dependency(\.recommender) private var recommender

    @State private var profile: ProfileSummary?
    @State private var status: RecStatus?
    @State private var isOnboardingPresented = false
    @State private var confirmResetTaste = false
    @State private var confirmClearAll = false
    /// A short line after an action («Вкус сброшен»), under the group it came from.
    @State private var notice: Notice?

    private enum Notice: Equatable {
        /// Under «Ваш вкус» (the export): good or not.
        case taste(String, ok: Bool)
        case reset(String)
    }

    /// The daily limits offered for the background reading.
    private static let dailyLimits = [150, 300, 600]

    var body: some View {
        // The Settings window's own spacing between groups.
        VStack(alignment: .leading, spacing: 22) {
            tasteGroup
            homeGroup
            showGroup
            sourcesGroup
            catalogueGroup
            resetGroup
        }
            .task {
                await refreshProfile()
                // Redrawn as the taste changes (a rating, a batch of the catalogue).
                for await _ in recommender.updates() {
                    await refreshProfile()
                }
            }
            .task {
                while !Task.isCancelled {
                    let status = await recommender.status()
                    withAnimation(.snappy) { self.status = status }
                    try? await Task.sleep(for: .seconds(3))
                }
            }
            .kpTasteOnboardingSheet(isPresented: $isOnboardingPresented)
            .onChange(of: isOnboardingPresented) {
                if !isOnboardingPresented {
                    Task { await refreshProfile() }
                }
            }
    }

    // MARK: - Ваш вкус

    private var tasteGroup: some View {
        SettingsGroup(title: L("Ваш вкус"), footer: tasteFooter) {
            VStack(alignment: .leading, spacing: 12) {
                let chips = profile.map { TasteSummary.chips($0, limit: 10) } ?? []
                if chips.isEmpty {
                    HStack(spacing: 10) {
                        Image(hi: "sparkles")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(KP.sun)
                        Text(verbatim: profile == nil ? L("Собираем…") : L("Пока мало данных: смотрите, отмечайте «Нравится» — и здесь появится ваш вкус"))
                            .font(KP.font(13, .medium))
                            .foregroundStyle(KP.fg70)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    FlowLayout(spacing: 6) {
                        ForEach(chips, id: \.self) { chip in
                            Text(verbatim: chip)
                                .font(KP.font(12.5, .semibold))
                                .foregroundStyle(KP.fg)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                                .kpPillGround()
                        }
                    }
                    .transition(.opacity)
                }

                if let counts = profile.flatMap(TasteSummary.counts) {
                    Text(verbatim: counts)
                        .font(KP.font(12))
                        .foregroundStyle(KP.fg55)
                }

                HStack(spacing: 8) {
                    Button {
                        isOnboardingPresented = true
                    } label: {
                        Label {
                            Text(verbatim: L("Уточнить вкус"))
                        } icon: {
                            Image(hi: "hand.thumbsup")
                        }
                    }
                    .buttonStyle(KPSecondaryButtonStyle(size: 13))
                    .help(L("Оценить до 12 своих тайтлов и выбрать, чего не показывать — около минуты"))

                    Button {
                        importRatings()
                    } label: {
                        Label {
                            Text(verbatim: L("Импорт оценок…"))
                        } icon: {
                            Image(hi: "square.and.arrow.down")
                        }
                    }
                    .buttonStyle(KPSecondaryButtonStyle(size: 13))
                    .help(L("Оценки из IMDb (Your Ratings → Export) или Letterboxd (Settings → Import & Export): файл CSV"))

                    Button {
                        export()
                    } label: {
                        Label {
                            Text(verbatim: L("Экспорт…"))
                        } icon: {
                            Image(hi: "square.and.arrow.up")
                        }
                    }
                    .buttonStyle(KPSecondaryButtonStyle(size: 13))
                    .help(L("Сохранить оценки, отметки и вкус в файл JSON: ваши данные принадлежат вам"))

                    Spacer(minLength: 0)

                    if case let .taste(text, ok) = notice {
                        SettingsStatusLine(text: text, symbol: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill", tone: ok ? .good : .bad)
                            .lineLimit(1)
                            .transition(.opacity)
                    }
                }
            }
            .animation(.smooth(duration: 0.3), value: profile)
        }
    }

    private var tasteFooter: String {
        L("Вкус строится из «Досмотреть», закладок, просмотров на этом Mac и ваших оценок. Никуда не отправляется.")
    }

    // MARK: - Главная

    private var homeGroup: some View {
        SettingsGroup(title: L("Главная")) {
            SettingsRow(title: L("Наверху главной"), subtitle: heroSubtitle) {
                Picker(selection: $heroMode) {
                    Text(verbatim: L("Сегодня вечером")).tag(HeroMode.tonight.rawValue)
                    Text(verbatim: L("Тренды")).tag(HeroMode.trends.rawValue)
                    Text(verbatim: L("Скрыть")).tag(HeroMode.hidden.rawValue)
                } label: {
                    Text(verbatim: L("Наверху главной"))
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
            }

            SettingsRow(title: L("Знакомое или новое"), subtitle: familiaritySubtitle) {
                HStack(spacing: 8) {
                    Text(verbatim: L("Знакомое"))
                        .font(KP.font(12, .medium))
                        .foregroundStyle(KP.fg55)
                    Slider(value: $familiarity, in: 0 ... 1) {
                        Text(verbatim: L("Знакомое или новое"))
                    }
                    .labelsHidden()
                    .controlSize(.small)
                    .frame(width: 150)
                    Text(verbatim: L("Новое"))
                        .font(KP.font(12, .medium))
                        .foregroundStyle(KP.fg55)
                }
            }
        }
    }

    private var heroSubtitle: String {
        switch HeroMode(rawValue: heroMode) ?? .tonight {
        case .tonight: L("Один главный вариант и два запасных под ваш вкус и время дня")
        case .trends: L("Что сейчас популярно на сайте, как раньше")
        case .hidden: L("Главная начинается с «Продолжить просмотр»")
        }
    }

    private var familiaritySubtitle: String {
        switch familiarity {
        case ..<0.2: L("Только проверенное: продолжения, похожее на любимое")
        case ..<0.55: L("В основном похожее на ваше, иногда что-то новое")
        case ..<0.8: L("Поровну похожего и новых жанров и стран")
        default: L("Больше открытий: жанры и страны, которые вы редко смотрите")
        }
    }

    // MARK: - Что показывать

    private var showGroup: some View {
        SettingsGroup(title: L("Что показывать")) {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(verbatim: L("Не показывать"))
                        .font(KP.font(13.5, .medium))
                        .foregroundStyle(KP.fg)
                    Text(verbatim: L("Эти виды и жанры не попадут в рекомендации"))
                        .font(KP.font(12))
                        .foregroundStyle(KP.fg55)
                }
                FlowLayout(spacing: 6) {
                    ForEach(ExclusionChip.allCases) { chip in
                        KPPill(title: chip.title, selected: excludedChips.contains(chip)) {
                            toggle(chip)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            SettingsRow(title: L("Возраст"), subtitle: L("Не советовать то, что старше этой отметки")) {
                Picker(selection: Binding(get: { AgeLimit(stored: maxAge) }, set: { maxAge = $0.rawValue })) {
                    ForEach(AgeLimit.allCases) { limit in
                        Text(verbatim: limit.title).tag(limit)
                    }
                } label: {
                    Text(verbatim: L("Возраст"))
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }

            SettingsToggle(
                title: L("Спрашивать оценку после просмотра"),
                subtitle: L("Когда фильм дошёл до титров или закончился сезон: «Как вам?» на 10 секунд, один раз на тайтл"),
                isOn: $askAfterWatch
            )
        }
    }

    private var excludedChips: Set<ExclusionChip> {
        ExclusionChip.selected(kinds: excludedKinds, genres: excludedGenres)
    }

    private func toggle(_ chip: ExclusionChip) {
        var chips = excludedChips
        if chips.contains(chip) {
            chips.remove(chip)
        } else {
            chips.insert(chip)
        }
        let applied = ExclusionChip.apply(chips, kinds: excludedKinds, genres: excludedGenres)
        withAnimation(.snappy(duration: 0.2)) {
            excludedKinds = applied.kinds
            excludedGenres = applied.genres
        }
    }

    // MARK: - Учитывать

    private var sourcesGroup: some View {
        SettingsGroup(title: L("Учитывать"), footer: L("Выключенное не участвует во вкусе, но и не удаляется.")) {
            SettingsToggle(title: L("Просмотры на этом Mac"), subtitle: L("Что и насколько досмотрено в плеере приложения"), isOn: $useLocalHistory)
            SettingsToggle(title: L("Список «Досмотреть»"), subtitle: L("Начатое и просмотренное на сайте и на ТВ"), isOn: $useAccountList)
            SettingsToggle(title: L("Закладки"), subtitle: L("Папки вроде «Любимое» говорят о вкусе, «На потом» — о намерении"), isOn: $useBookmarks)
        }
    }

    // MARK: - Изучение каталога

    private var catalogueGroup: some View {
        SettingsGroup(
            title: L("Изучение каталога"),
            footer: L("Приложение открывает страницы сайта в фоне под вашим аккаунтом — сайт видит эти открытия, как если бы вы листали сами.")
        ) {
            SettingsToggle(
                title: L("Изучать каталог в фоне"),
                subtitle: isLoggedIn ? L("Жанры, люди и связи тайтлов делают рекомендации точнее; страницы читаются по одной, не чаще раза в 3 секунды") : L("Только после входа: гостям сайт страницы тайтлов не показывает"),
                isOn: $crawlEnabled
            )

            SettingsRow(title: L("Страниц в день"), subtitle: L("Больше — быстрее растёт каталог")) {
                Picker(selection: $crawlDailyLimit) {
                    ForEach(Self.dailyLimits, id: \.self) { limit in
                        Text(verbatim: "\(limit)").tag(limit)
                    }
                } label: {
                    Text(verbatim: L("Страниц в день"))
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
                .disabled(!crawlEnabled)
            }
            .opacity(crawlEnabled ? 1 : 0.5)

            SettingsRow(title: L("Сейчас"), subtitle: statusLine) {
                if status?.isEnriching == true, crawlEnabled {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.mini)
                        Text(verbatim: L("изучаем"))
                            .font(KP.font(12, .medium))
                            .foregroundStyle(KP.fg55)
                    }
                    .transition(.opacity)
                }
            }
        }
    }

    private var statusLine: String {
        guard let status else { return L("Считаем…") }
        return CatalogueStatusText.line(
            known: status.known, pages: status.pages, fetchedToday: status.fetchedToday,
            dailyLimit: status.dailyLimit > 0 ? status.dailyLimit : crawlDailyLimit, enabled: crawlEnabled && isLoggedIn
        )
    }

    // MARK: - Сброс

    private var resetGroup: some View {
        SettingsGroup(title: L("Сброс")) {
            SettingsRow(title: L("Сбросить вкус"), subtitle: L("Забыть, что выведено из просмотров, и показы. Ваши оценки и исключения останутся")) {
                Button {
                    confirmResetTaste = true
                } label: {
                    Text(verbatim: L("Сбросить"))
                }
                .buttonStyle(KPSecondaryButtonStyle(size: 13))
            }

            SettingsRow(title: L("Очистить данные рекомендаций"), subtitle: resetSubtitle) {
                Button {
                    confirmClearAll = true
                } label: {
                    Text(verbatim: L("Очистить"))
                }
                .buttonStyle(KPSecondaryButtonStyle(size: 13))
            }
        }
        .confirmationDialog(Text(verbatim: L("Сбросить вкус?")), isPresented: $confirmResetTaste) {
            Button(role: .destructive) {
                Task {
                    await recommender.resetTaste()
                    await refreshProfile()
                    show(.reset(L("Вкус сброшен: он соберётся заново из того, что вы смотрите")))
                }
            } label: {
                Text(verbatim: L("Сбросить"))
            }
        } message: {
            Text(verbatim: L("Оценки «Не моё · Нравится · Обожаю» и исключения сохранятся."))
        }
        .confirmationDialog(Text(verbatim: L("Очистить все данные рекомендаций?")), isPresented: $confirmClearAll) {
            Button(role: .destructive) {
                Task {
                    await recommender.clearAll()
                    RecCardMarks.shared.forgetAll()
                    await refreshProfile()
                    show(.reset(L("Данные рекомендаций очищены")))
                }
            } label: {
                Text(verbatim: L("Очистить"))
            }
        } message: {
            Text(verbatim: L("Пропадут оценки, отметки «Скрыть» и «Уже смотрел», история показов и вкус. Изученный каталог останется. Отменить это нельзя — можно сначала сделать «Экспорт…»."))
        }
    }

    private var resetSubtitle: String {
        if case let .reset(text) = notice { return text }
        return L("Оценки, отметки, показы и вкус. Изученный каталог тайтлов останется")
    }

    // MARK: - Actions

    private func refreshProfile() async {
        let profile = await recommender.home(false)?.output.profile ?? .empty
        withAnimation(.smooth(duration: 0.3)) { self.profile = profile }
    }

    private func show(_ notice: Notice) {
        withAnimation(.smooth(duration: 0.25)) { self.notice = notice }
        Task {
            try? await Task.sleep(for: .seconds(4))
            withAnimation(.smooth(duration: 0.25)) {
                if self.notice == notice { self.notice = nil }
            }
        }
    }

    /// «Импорт оценок…»: an IMDb or Letterboxd CSV export; what was recognised is said in the line beside the buttons.
    private func importRatings() {
        Task {
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [.commaSeparatedText, .plainText]
            panel.allowsMultipleSelection = false
            panel.message = L("Файл оценок из IMDb (ratings.csv) или Letterboxd (ratings.csv / diary.csv)")
            panel.prompt = L("Импортировать")
            guard await panel.begin() == .OK, let url = panel.url,
                  let text = try? String(contentsOf: url, encoding: .utf8)
            else { return }
            guard let result = await recommender.importRatings(text) else {
                show(.taste(L("Это не экспорт IMDb или Letterboxd"), ok: false))
                return
            }
            show(.taste(
                L("\(result.source): узнали \(result.matched) из \(result.total), на сайте уже нашлось \(result.onSite) — остальные подтянутся в фоне"),
                ok: result.matched > 0
            ))
        }
    }

    /// «Экспорт…»: everything the recommendations know, as JSON, where you choose.
    private func export() {
        Task {
            guard let data = await recommender.exportJSON() else {
                show(.taste(L("Пока нечего сохранять"), ok: false))
                return
            }
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.json]
            panel.canCreateDirectories = true
            panel.nameFieldStringValue = L("\(AppInfo.name) — вкус \(Date.now.formatted(.iso8601.year().month().day())).json")
            panel.message = L("Оценки, отметки и вкус: всё, что знают рекомендации")
            panel.prompt = L("Сохранить")
            guard await panel.begin() == .OK, let url = panel.url else { return }
            do {
                try data.write(to: url, options: .atomic)
                show(.taste(L("Сохранено: \(url.lastPathComponent)"), ok: true))
            } catch {
                show(.taste(L("Не получилось сохранить: \(error.localizedDescription)"), ok: false))
            }
        }
    }
}
