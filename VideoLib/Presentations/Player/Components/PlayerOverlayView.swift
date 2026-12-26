import AVKit
import ComposableArchitecture
import Defaults
import SwiftUI

/// The player's controls over the picture, in Liquid Glass: close, picture in picture, AirPlay and full screen at the
/// top left, the sound at the top right; −10 s, play/pause and +10 s in the middle; the title and the subtitles, voice
/// and settings over the scrubber, «О фильме» and «Серии» under it, each opening a panel. All of it fades away a few seconds into playback.
/// Sizes follow the player window's tier (`kpMetrics`): a MacBook's full screen gets the compact set.
struct PlayerOverlayView: View {
    let player: AVPlayer

    @Environment(StoreOf<PlayerFeature>.self) private var store
    @Environment(PlayerEngine.self) private var engine
    @Environment(\.kpMetrics) private var metrics

    @Default(.videoGravity) private var videoGravity
    @Default(.ambientLight) private var ambientLight
    @Default(.rate) private var rate
    @Default(.isUserPremium) private var isUserPremium

    private enum Panel { case info, episodes }

    @State private var panel: Panel?
    @State private var isFullScreen = false
    @State private var panelSeason: MovieSeason?
    /// The bottom bar's height, so a panel sits just above it whatever the tier.
    @State private var bottomBarHeight: CGFloat = 150

    var body: some View {
        ZStack {
            scrims

            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                bottomBar
            }

            centerControls
                .opacity(panel == nil ? 1 : 0)
                .scaleEffect(panel == nil ? 1 : 0.9)
                .allowsHitTesting(panel == nil)

            if panel == .episodes, let seasons = store.seasons {
                episodesPanel(seasons)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if panel == .info {
                infoPanel
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .opacity(store.isMaskShow ? 1 : 0)
        .allowsHitTesting(store.isMaskShow)
        .animation(.easeInOut(duration: 0.28), value: store.isMaskShow)
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: panel)
        .onChange(of: store.isMaskShow) {
            if !store.isMaskShow { closePanel() }
        }
        .onAppear {
            isFullScreen = Windows.player.window?.styleMask.contains(.fullScreen) == true
            syncTrafficLights(fullScreen: isFullScreen)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didExitFullScreenNotification)) { _ in
            syncTrafficLights(fullScreen: false)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didEnterFullScreenNotification)) { _ in
            isFullScreen = Windows.player.window?.styleMask.contains(.fullScreen) == true
            syncTrafficLights(fullScreen: isFullScreen)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willExitFullScreenNotification)) { _ in
            isFullScreen = false
        }
        #if DEBUG
        .task {
            // Test hooks: KP_CONTROLS keeps the controls up, KP_EPISODES opens the «Серии» panel.
            let env = ProcessInfo.processInfo.environment
            try? await Task.sleep(for: .seconds(4))
            if env["KP_CONTROLS"] != nil { store.send(.lockMask(true)) }
            if env["KP_EPISODES"] != nil, store.isSeries { toggle(.episodes) }
            // KP_PAUSE: pauses, for the pause screen (with KP_PAUSE_DELAY=1 it comes a second later).
            if env["KP_PAUSE"] != nil, store.isPlaying { store.send(.playPauseTapped) }
            // KP_HUD: three jumps forward, as from the arrow key.
            if env["KP_HUD"] != nil {
                for _ in 0 ..< 3 {
                    store.send(.moveCommand(.right))
                    try? await Task.sleep(for: .milliseconds(250))
                }
            }
        }
        #endif
    }

    /// In a window the system's three buttons give way to the player's own, as in the TV app (⌘W and ⌘M keep working); in
    /// full screen they are on the strip that comes down with the menu bar.
    private func syncTrafficLights(fullScreen: Bool) {
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            Windows.player.window?.standardWindowButton(button)?.isHidden = !fullScreen
        }
    }

    // MARK: - Scrims

    /// The picture darkens at the top and the bottom, so the controls read over a bright frame; smaller controls need
    /// less of it.
    private var scrims: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [.black.opacity(0.4), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: metrics.compact ? 130 : 150)
            Spacer()
            LinearGradient(colors: [.clear, .black.opacity(0.35), .black.opacity(0.65)], startPoint: .top, endPoint: .bottom)
                .frame(height: metrics.compact ? 240 : 280)
        }
        .background(Color.black.opacity(0.3))
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // MARK: - Top

    private var topBar: some View {
        HStack(alignment: .center, spacing: 12) {
            Button {
                Windows.player.window?.performClose(nil)
            } label: {
                Image(hi: "xmark")
            }
            .buttonStyle(KPGlassIconButtonStyle())
            .help(L("Закрыть плеер"))

            HStack(spacing: 6) {
                if engine.pipController != nil, AVPictureInPictureController.isPictureInPictureSupported() {
                    Button {
                        store.send(.pictureInPictureTapped)
                    } label: {
                        Image(hi: "pip.enter")
                    }
                    .buttonStyle(PlainIconStyle())
                    .disabled(store.isPictureInPictureActive || !store.isPictureInPicturePossible)
                    .help(L("Картинка в картинке"))
                }

                if store.routesDetected {
                    AirPlayButtonView(player: player) { isPressed in
                        store.send(isPressed ? .lockMask(true) : .unlockMask(true), animation: .easeInOut)
                    }
                    .frame(width: 32, height: 28)
                }

                Button {
                    store.send(.userActivity)
                    Windows.player.window?.toggleFullScreen(nil)
                } label: {
                    Image(hi: isFullScreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                }
                .buttonStyle(PlainIconStyle())
                .keyboardShortcut("f", modifiers: [])
                .help(L("Во весь экран (F)"))
            }
            .padding(.horizontal, 8)
            .frame(height: metrics.playerTransport)
            .kpClearGlass(in: Capsule())

            Spacer()

            HStack(spacing: 8) {
                SliderWithoutTextView(value: Binding {
                    store.volume
                } set: { volume in
                    store.send(.volumeChanged(volume))
                }, inRange: 0 ... 1, activeFillColor: KP.fg, fillColor: KP.fg, emptyColor: KP.fg.opacity(0.3), height: 6)
                    .frame(width: metrics.compact ? 104 : 124, height: 12)

                Button {
                    store.send(.toggleMuteTapped)
                } label: {
                    Image(hi: store.isMuted || store.volume <= 0 ? "speaker.slash.fill" : store.volume < 0.5 ? "speaker.wave.1.fill" : "speaker.wave.3.fill")
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(PlainIconStyle())
                .keyboardShortcut(.init("m"), modifiers: [])
                .help(L("Звук (M)"))
            }
            .padding(.leading, 16)
            .padding(.trailing, 8)
            .frame(height: metrics.playerTransport)
            .kpClearGlass(in: Capsule())
        }
        .padding(.top, isFullScreen ? 44 : 20) // clear of that strip
        .padding(.horizontal, KP.gutter / 2) // no traffic lights here: the player has its own buttons
    }

    // MARK: - Middle

    private var centerControls: some View {
        HStack(spacing: metrics.compact ? 64 : 88) {
            Button {
                store.send(.skip(-10), animation: .easeInOut(duration: 0.15))
            } label: {
                Image(hi: "gobackward.10")
            }
            .buttonStyle(KPGlassIconButtonStyle(diameter: metrics.playerSkip, symbolScale: 0.42))
            .help(L("Назад на 10 секунд (←)"))

            ZStack {
                if store.isLoading {
                    KPLoadingView()
                        .frame(width: metrics.playerMain, height: metrics.playerMain)
                        .kpGlass(in: Circle())
                } else {
                    Button {
                        store.send(.playPauseTapped)
                    } label: {
                        // The triangle's weight sits left of its box: nudged right by ~7% of the glyph so it looks
                        // centred in the circle (a fixed 3 pt was too much at the smaller sizes).
                        Image(hi: store.isPlaying ? "pause.fill" : "play.fill")
                            .contentTransition(.symbolEffect(.replace.downUp))
                            .offset(x: store.isPlaying ? 0 : metrics.playerMain * 0.38 * 0.07)
                    }
                    .buttonStyle(KPGlassIconButtonStyle(diameter: metrics.playerMain, symbolScale: 0.38))
                    .keyboardShortcut(.space, modifiers: [])
                    .help(L("Пауза (пробел)"))
                }
            }
            .frame(width: metrics.playerMain, height: metrics.playerMain)

            Button {
                store.send(.skip(10), animation: .easeInOut(duration: 0.15))
            } label: {
                Image(hi: "goforward.10")
            }
            .buttonStyle(KPGlassIconButtonStyle(diameter: metrics.playerSkip, symbolScale: 0.42))
            .help(L("Вперёд на 10 секунд (→)"))
        }
    }

    // MARK: - Bottom

    private var bottomBar: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom, spacing: 18) {
                VStack(alignment: .leading, spacing: 5) {
                    if let line = subtitleLine {
                        Text(verbatim: line)
                            .font(KP.font(metrics.playerSubtitle, .semibold))
                            .foregroundStyle(KP.fg70)
                            .lineLimit(1)
                    }
                    Text(verbatim: store.name)
                        .font(KP.font(metrics.playerTitle, .heavy))
                        .tracking(-0.5)
                        .foregroundStyle(KP.fg)
                        .lineLimit(1)
                        .help(store.name)
                }

                Spacer(minLength: 20)

                HStack(spacing: 6) {
                    if !store.subtitlesOptions.isEmpty {
                        subtitlesMenu
                    }

                    if store.actings.count > 1 {
                        voiceMenu
                    }

                    settingsMenu
                }
                .padding(.horizontal, 8)
                .frame(height: metrics.playerTransport)
                .kpClearGlass(in: Capsule())
            }

            SeekBarView()

            HStack(spacing: 10) {
                KPGlassGroup(spacing: 10) {
                    HStack(spacing: 10) {
                        if store.synopsis != nil || !store.facts.isEmpty {
                            Button(store.isSeries ? L("О сериале") : L("О фильме")) {
                                toggle(.info)
                            }
                            .buttonStyle(KPGlassButtonStyle())
                        }

                        if store.isSeries {
                            Button(L("Серии")) {
                                toggle(.episodes)
                            }
                            .buttonStyle(KPGlassButtonStyle())

                            Button {
                                store.send(.previousTrackTapped, animation: .easeInOut(duration: 0.15))
                            } label: {
                                Image(hi: "backward.end.fill")
                            }
                            .buttonStyle(KPGlassIconButtonStyle(onPress: lockWhilePressed))
                            .disabled(!store.hasPreviousEpisode)
                            .opacity(store.hasPreviousEpisode ? 1 : 0.4)
                            .help(L("Предыдущая серия"))

                            Button {
                                store.send(.nextTrackTapped, animation: .easeInOut(duration: 0.15))
                            } label: {
                                Image(hi: "forward.end.fill")
                            }
                            .buttonStyle(KPGlassIconButtonStyle(onPress: lockWhilePressed))
                            .disabled(!store.hasNextEpisode)
                            .opacity(store.hasNextEpisode ? 1 : 0.4)
                            .help(L("Следующая серия"))
                        }
                    }
                }

                Spacer(minLength: 12)

                PlayerClock(left: max(0, store.duration - store.currentTime), rate: rate)
            }
        }
        .padding(.horizontal, KP.gutter / 2)
        .padding(.bottom, metrics.compact ? 20 : 24)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { bottomBarHeight = $0 }
    }

    /// «1 сезон · 4 серия · «Пилот» · Дубляж», or just the voice-over for a film.
    private var subtitleLine: String? {
        var parts: [String] = []
        if let season = store.season, let episode = store.episode {
            parts.append(season.name.first?.isNumber == true ? L("\(season.name) сезон") : season.name)
            parts.append(episode.name.first?.isNumber == true ? L("\(episode.name) серия") : episode.name)
            if let title = store.episodeTitle { parts.append("«\(title)»") }
        }
        if !store.voiceActing.name.isEmpty { parts.append(store.voiceActing.name) }
        return parts.isEmpty ? nil : parts.joined(separator: "  ·  ")
    }

    private func lockWhilePressed(_ isPressed: Bool) {
        store.send(isPressed ? .lockMask(true) : .unlockMask(true), animation: .easeInOut)
    }

    private var subtitlesMenu: some View {
        Menu {
            Picker(L("Субтитры"), selection: Binding {
                store.subtitles
            } set: { subtitles in
                store.send(.subtitlesSelected(subtitles))
            }) {
                Text(verbatim: L("Без субтитров")).tag(nil as String?)

                ForEach(store.subtitlesOptions) { subtitles in
                    Text(subtitles.displayName).tag(subtitles.tag as String?)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Image(hi: store.subtitles == nil ? "captions.bubble" : "captions.bubble.fill")
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(PlainIconStyle(onPress: lockWhilePressed))
        .fixedSize()
        .help(L("Субтитры"))
    }

    private var voiceMenu: some View {
        Menu {
            Picker(L("Озвучка"), selection: Binding {
                store.voiceActing.translatorId
            } set: { id in
                guard let acting = store.actings.first(where: { $0.translatorId == id }) else { return }
                store.send(.voiceSelected(acting))
            }) {
                ForEach(store.actings) { acting in
                    Text(verbatim: voiceLabel(acting)).tag(acting.translatorId)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Image(hi: "waveform")
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(PlainIconStyle(onPress: lockWhilePressed))
        .fixedSize()
        .help(L("Озвучка"))
    }

    private var settingsMenu: some View {
        Menu {
            if !store.movie.getAvailableQualities().isEmpty {
                Picker(selection: Binding {
                    store.quality
                } set: {
                    store.send(.qualitySelected($0))
                }) {
                    ForEach(store.movie.getAvailableQualities(), id: \.self) { value in
                        Text(value).tag(value)
                    }
                } label: {
                    Label(L("Качество"), image: "hi.4k.tv")
                }
                .pickerStyle(.menu)
            }

            Picker(selection: $rate) {
                ForEach(PlayerEngine.rates, id: \.self) { value in
                    Text(verbatim: value == 1 ? L("Обычная") : "\(value)×").tag(value)
                }
            } label: {
                Label(L("Скорость"), image: "hi.gauge.with.needle")
            }
            .pickerStyle(.menu)

            Picker(selection: Binding {
                store.timer
            } set: {
                store.send(.timerSelected($0))
            }) {
                Text(verbatim: L("Выключен")).tag(nil as Int?)

                ForEach(store.times, id: \.self) { time in
                    Text(verbatim: time == -1 ? L("До конца серии") : time >= 3600 ? L("1 час") : L("\(time / 60) минут")).tag(time as Int?)
                }
            } label: {
                Label(L("Таймер сна"), image: "hi.moon.zzz")
            }
            .pickerStyle(.menu)

            Picker(selection: $videoGravity) {
                ForEach(VideoGravity.allCases) { videoGravity in
                    Text(videoGravity.localizedKey).tag(videoGravity)
                }
            } label: {
                Label(L("Картинка"), image: "hi.arrow.up.left.and.arrow.down.right.rectangle")
            }
            .pickerStyle(.menu)

            Toggle(isOn: $ambientLight) {
                Label(L("Подсветка вокруг видео"), image: "hi.light.panel")
            }
        } label: {
            Image(hi: "gauge.with.needle")
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(PlainIconStyle(onPress: lockWhilePressed))
        .fixedSize()
        .help(L("Качество, скорость, таймер сна"))
    }

    /// «Дубляж  ·  42% · с рекламой»: the share of the viewers and the site's marks, as on the title's page.
    private func voiceLabel(_ acting: MovieVoiceActing) -> String {
        var parts: [String] = []
        if let percent = store.popularity.first(where: { $0.name == acting.name })?.percent {
            parts.append(percent < 1 ? "<1%" : "\(Int(percent.rounded()))%")
        }
        if acting.isAds == "1" { parts.append(L("с рекламой")) }
        if acting.isCamrip == "1" { parts.append("CAMRip") }
        if acting.isDirector == "1" { parts.append(L("реж. версия")) }
        if acting.isPremium, isUserPremium == nil { parts.append(L("премиум")) }
        return parts.isEmpty ? acting.name : "\(acting.name)  ·  \(parts.joined(separator: " · "))"
    }

    // MARK: - Episodes

    private func toggle(_ next: Panel) {
        guard panel != next else { return closePanel() }
        if next == .episodes { panelSeason = store.season }
        if panel == nil { store.send(.lockMask(true)) }
        panel = next
    }

    private func closePanel() {
        guard panel != nil else { return }
        panel = nil
        store.send(.unlockMask(true))
    }

    /// «О фильме»: the facts and the description.
    private var infoPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center) {
                Text(verbatim: store.name)
                    .font(KP.font(17, .bold))
                    .foregroundStyle(KP.fg)
                    .lineLimit(1)
                Spacer()
                Button {
                    closePanel()
                } label: {
                    Image(hi: "xmark")
                }
                .buttonStyle(KPGlassIconButtonStyle(diameter: 28))
                .keyboardShortcut(.cancelAction)
            }

            if !store.facts.isEmpty {
                Text(verbatim: store.facts.joined(separator: "  ·  "))
                    .font(KP.font(13, .medium))
                    .foregroundStyle(KP.fg70)
            }

            if let synopsis = store.synopsis {
                Text(verbatim: synopsis)
                    .font(KP.font(14))
                    .lineSpacing(4)
                    .foregroundStyle(KP.fg80)
                    .lineLimit(8)
            }
        }
        .padding(18)
        .frame(maxWidth: 620)
        .kpGlass(in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.horizontal, KP.gutter)
        .padding(.bottom, bottomBarHeight + 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
    }

    private func episodesPanel(_ seasons: [MovieSeason]) -> some View {
        let season = panelSeason ?? store.season ?? seasons.first
        let watchedEpisodes = store.watchedEpisodes

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                Text(verbatim: L("Серии"))
                    .font(KP.font(17, .bold))
                    .foregroundStyle(KP.fg)
                Spacer()
                Button {
                    closePanel()
                } label: {
                    Image(hi: "xmark")
                }
                .buttonStyle(KPGlassIconButtonStyle(diameter: 28))
                .keyboardShortcut(.cancelAction)
            }

            if seasons.count > 1 {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(seasons) { item in
                            KPPill(title: item.name.first?.isNumber == true ? L("\(item.name) сезон") : item.name, selected: item == season) {
                                withAnimation(.snappy) { panelSeason = item }
                            }
                        }
                    }
                }
                .scrollIndicators(.never)
            }

            if let season {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(season.episodes) { episode in
                                let current = season == store.season && episode == store.episode
                                // Watched ones are greyed with a tick, as on the TV.
                                let watched = !current && watchedEpisodes.contains(PlayerFeature.State.episodeKey(season, episode))
                                KPPill(
                                    title: episode.name.first?.isNumber == true ? L("\(episode.name) серия") : episode.name,
                                    detail: watched ? "✓" : nil,
                                    selected: current,
                                    dimmed: watched
                                ) {
                                    store.send(.episodeSelected(season, episode))
                                    closePanel()
                                }
                                .id(episode.id)
                            }
                        }
                    }
                    .scrollIndicators(.never)
                    .onAppear {
                        if let episode = store.episode { proxy.scrollTo(episode.id, anchor: .center) }
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: 980)
        .kpGlass(in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.horizontal, KP.gutter)
        .padding(.bottom, bottomBarHeight + 12)
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
}

/// A bare icon inside a glass capsule.
private struct PlainIconStyle: ButtonStyle {
    /// Told when it's held, to keep the controls up while its menu is open.
    var onPress: ((Bool) -> Void)? = nil

    func makeBody(configuration: Configuration) -> some View {
        KPHoverable { hover in
            configuration.label
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(hover ? KP.fg : KP.fg80)
                .frame(width: 32, height: 28)
                .contentShape(Rectangle())
                .scaleEffect(configuration.isPressed ? 0.9 : 1)
                .onChange(of: configuration.isPressed) { onPress?(configuration.isPressed) }
        }
    }
}

/// «Закончится в 13:04» in a glass capsule, 24-hour like the rest of the app (not the system's 12-hour English format).
private struct PlayerClock: View {
    /// Seconds still to go.
    let left: Double
    let rate: Float

    @Environment(\.kpMetrics) private var metrics

    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    var body: some View {
        TimelineView(.everyMinute) { context in
            if left > 0, left < 60 * 60 * 24 {
                let end = context.date.addingTimeInterval(left / Double(max(rate, 0.25)))
                Text(verbatim: L("Закончится в \(Self.formatter.string(from: end))"))
                    .font(KP.font(13, .semibold).monospacedDigit())
                    .foregroundStyle(KP.fg)
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, 14)
                    .frame(height: metrics.playerTransport)
                    .kpClearGlass(in: Capsule())
            }
        }
    }
}
