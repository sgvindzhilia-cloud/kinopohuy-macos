import AVKit
import ComposableArchitecture
import Defaults
import SwiftUI

/// The player, on its side: the system player's layout in Liquid Glass. A touch shows or hides the controls, two on the
/// left or right half jump 10 s.
struct PlayerScreen: View {
    @State private var engine: PlayerEngine
    @State private var store: StoreOf<PlayerFeature>

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    init(data: PlayerData) {
        let engine = PlayerEngine()

        _engine = State(initialValue: engine)
        _store = State(initialValue: Store(initialState: PlayerFeature.State(data: data)) { PlayerFeature(engine: engine) })
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let error = store.error {
                ErrorNote(error: error.base) { store.send(.retryTapped) }
            } else {
                PlayerLayerView(playerLayer: engine.playerLayer)
                    .ignoresSafeArea()

                touches

                if store.isPauseScreenShown { PauseCard(store: store) }

                PlayerControls(store: store, engine: engine) { dismiss() }
                    .opacity(store.isMaskShow || store.isLoading ? 1 : 0)
                    .allowsHitTesting(store.isMaskShow || store.isLoading)

                hud
                nextEpisode
            }

            if store.error != nil { closeButton }
        }
        .foregroundStyle(.white)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.25), value: store.isMaskShow)
        .onAppear {
            PhoneAppDelegate.turn(to: .landscape)
            store.send(.task)
        }
        .onDisappear {
            PhoneAppDelegate.turn(to: .portrait)
            store.send(.disappeared)
        }
        .onChange(of: store.isDismissed) {
            if store.isDismissed { dismiss() }
        }
    }

    private var closeButton: some View {
        VStack {
            HStack {
                GlassIcon(icon: "xmark", label: L("Закрыть")) { dismiss() }
                Spacer()
            }
            Spacer()
        }
        .padding(16)
    }

    private var touches: some View {
        GeometryReader { proxy in
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    SpatialTapGesture(count: 2)
                        .onEnded { value in
                            store.send(.skip(value.location.x < proxy.size.width / 2 ? -10 : 10), animation: .easeInOut(duration: 0.15))
                        }
                        .exclusively(before: TapGesture().onEnded { toggleControls() })
                )
        }
        .ignoresSafeArea()
    }

    private func toggleControls() {
        if store.isMaskShow, store.isPlaying {
            store.send(.hideMaskFired, animation: .easeInOut)
        } else {
            store.send(.hoverChanged(isActive: true), animation: .easeInOut)
        }
    }

    /// Where it resumed, a jump, the voice-over it switched to.
    @ViewBuilder
    private var hud: some View {
        let text: String? = switch store.hud {
        case let .skip(seconds): "\(seconds > 0 ? "+" : "−")\(Int(abs(seconds))) \(L("с"))"
        case let .notice(_, text): text
        default: nil
        }
        if let text {
            VStack {
                Text(verbatim: text)
                    .font(.system(size: 15, weight: .semibold))
                    .padding(.horizontal, 18)
                    .frame(height: 40)
                    .glassEffect(.regular, in: .capsule)
                Spacer()
            }
            .padding(.top, 18)
            .allowsHitTesting(false)
            .transition(.opacity)
        }
    }

    /// In an episode's last minute: the next one, or the credits.
    @ViewBuilder
    private var nextEpisode: some View {
        if store.nextTimer != nil, store.isSeries, let (_, episode) = store.nextEpisode, !store.isPauseScreenShown {
            VStack {
                Spacer()
                HStack(spacing: 10) {
                    Spacer()
                    Button { store.send(.creditsTapped, animation: .smooth) } label: {
                        Text(verbatim: L("Смотреть титры"))
                            .font(.system(size: 15, weight: .semibold))
                            .padding(.horizontal, 18)
                            .frame(height: 46)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .glassEffect(.regular.interactive(), in: .capsule)

                    Button { store.send(.nextTrackTapped) } label: {
                        PrimaryLabel(title: L("Дальше: \(FilmScreen.episodeName(episode))"), wide: false)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.trailing, 8)
            .padding(.bottom, store.isMaskShow ? 118 : 24)
            .transition(.opacity)
        }
    }
}

/// The film's picture itself.
private struct PlayerLayerView: UIViewRepresentable {
    let playerLayer: AVPlayerLayer

    func makeUIView(context _: Context) -> LayerView { LayerView(playerLayer: playerLayer) }
    func updateUIView(_: LayerView, context _: Context) {}

    final class LayerView: UIView {
        private let playerLayer: AVPlayerLayer

        init(playerLayer: AVPlayerLayer) {
            self.playerLayer = playerLayer
            super.init(frame: .zero)
            layer.addSublayer(playerLayer)
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) { fatalError() }

        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            playerLayer.frame = bounds
            CATransaction.commit()
        }
    }
}

/// A round glass button of the player.
struct GlassIcon: View {
    let icon: String
    let label: String
    var size: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(hi: icon)
                .font(.system(size: size * 0.44))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.clear.interactive(), in: .circle)
        .accessibilityLabel(label)
    }
}

private struct PlayerControls: View {
    let store: StoreOf<PlayerFeature>
    let engine: PlayerEngine
    let close: () -> Void

    @Default(.rate) private var rate
    @Default(.videoGravity) private var videoGravity
    @State private var dragged: Double?

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                LinearGradient(colors: [.black.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom).frame(height: 120)
                Spacer()
                LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom).frame(height: 190)
            }
            .background(.black.opacity(0.25))
            .ignoresSafeArea()
            .allowsHitTesting(false)

            center

            VStack(spacing: 0) {
                top
                Spacer()
                bottom
            }
            .padding(.horizontal, 8)
            .padding(.top, 18)
            .padding(.bottom, 14)
        }
    }

    private var top: some View {
        HStack(spacing: 10) {
            GlassIcon(icon: "xmark", label: L("Закрыть"), action: close)
            HStack(spacing: 0) {
                if store.isPictureInPicturePossible {
                    plain("pip.enter", L("Картинка в картинке")) { store.send(.pictureInPictureTapped) }
                }
                AirPlayButton().frame(width: 46, height: 44)
            }
            .glassEffect(.clear.interactive(), in: .capsule)
            Spacer()
            GlassIcon(icon: store.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill", label: L("Звук")) { store.send(.toggleMuteTapped) }
        }
    }

    private var center: some View {
        HStack(spacing: 48) {
            GlassIcon(icon: "gobackward.10", label: L("Назад на 10 секунд"), size: 56) { store.send(.skip(-10), animation: .easeInOut(duration: 0.15)) }
            if store.isLoading {
                ProgressView().controlSize(.large).tint(.white).frame(width: 76, height: 76)
            } else {
                GlassIcon(icon: store.isPlaying ? "pause.fill" : "play.fill", label: store.isPlaying ? L("Пауза") : L("Играть"), size: 76) { store.send(.playPauseTapped) }
            }
            GlassIcon(icon: "goforward.10", label: L("Вперёд на 10 секунд"), size: 56) { store.send(.skip(10), animation: .easeInOut(duration: 0.15)) }
        }
        .opacity(dragged == nil ? 1 : 0)
    }

    private var bottom: some View {
        VStack(spacing: 10) {
            HStack(alignment: .bottom, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: subtitle)
                        .font(.system(size: 14))
                        .foregroundStyle(.white.opacity(0.75))
                        .lineLimit(1)
                    Text(verbatim: store.name)
                        .font(.system(size: 22, weight: .bold))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                menus
            }

            scrubber

            HStack {
                Text(verbatim: clock(dragged ?? store.currentTime)).frame(maxWidth: .infinity, alignment: .leading)
                if let endsAt { Text(verbatim: endsAt).foregroundStyle(.white.opacity(0.8)) }
                Text(verbatim: store.knownDuration.map { "−" + clock(max(0, $0 - (dragged ?? store.currentTime))) } ?? "").frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.system(size: 13, weight: .medium).monospacedDigit())
        }
    }

    /// «1 сезон, 4 серия · Дубляж», «2026 · Дубляж».
    private var subtitle: String {
        var parts: [String] = []
        if let season = store.season, let episode = store.episode {
            parts.append("\(FilmScreen.seasonName(season)), \(FilmScreen.episodeName(episode))")
        } else if let year = store.facts.first {
            parts.append(year)
        }
        if !store.voiceActing.name.isEmpty { parts.append(store.voiceActing.name) }
        return parts.joined(separator: " · ")
    }

    private var endsAt: String? {
        guard let duration = store.knownDuration else { return nil }
        let end = Date.now.addingTimeInterval(max(0, duration - store.currentTime) / Double(max(rate, 0.1)))
        return L("Закончится в \(end.formatted(date: .omitted, time: .shortened))")
    }

    private func clock(_ seconds: Double) -> String { PlayerFeature.clock(seconds) }

    // MARK: - Scrubber

    private var scrubber: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let duration = store.knownDuration ?? 0
            let fraction = duration > 0 ? min(1, max(0, (dragged ?? store.currentTime) / duration)) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.3))
                Capsule().fill(.white.opacity(0.3)).frame(width: width * buffered(duration))
                Capsule().fill(.white).frame(width: max(0, width * fraction))
            }
            .frame(height: dragged == nil ? 7 : 12)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard duration > 0 else { return }
                        if dragged == nil { store.send(.lockMask(true)) }
                        dragged = min(1, max(0, value.location.x / width)) * duration
                    }
                    .onEnded { _ in
                        if let dragged { store.send(.seek(dragged)) }
                        store.send(.unlockMask(true))
                        dragged = nil
                    }
            )
            .animation(.snappy(duration: 0.2), value: dragged == nil)
        }
        .frame(height: 26)
        .accessibilityElement()
        .accessibilityLabel(L("Перемотка"))
        .accessibilityValue(clock(store.currentTime))
        .accessibilityAdjustableAction { store.send(.skip($0 == .increment ? 10 : -10)) }
    }

    private func buffered(_ duration: Double) -> Double {
        guard duration > 0 else { return 0 }
        let end = store.loadedTimeRanges.map { ($0.start + $0.duration).seconds }.max() ?? 0
        return min(1, max(0, end / duration))
    }

    // MARK: - Menus

    private var menus: some View {
        HStack(spacing: 0) {
            if !store.subtitlesOptions.isEmpty {
                menu(store.subtitles == nil ? "captions.bubble" : "captions.bubble.fill", L("Субтитры")) {
                    Picker(L("Субтитры"), selection: Binding { store.subtitles } set: { store.send(.subtitlesSelected($0)) }) {
                        Text(verbatim: L("Без субтитров")).tag(String?.none)
                        ForEach(store.subtitlesOptions) { Text(verbatim: $0.displayName).tag(String?.some($0.tag)) }
                    }
                }
            }
            if store.actings.count > 1 {
                menu("waveform", L("Озвучка")) {
                    Picker(L("Озвучка"), selection: Binding { store.voiceActing.translatorId } set: { id in
                        if let acting = store.actings.first(where: { $0.translatorId == id }) { store.send(.voiceSelected(acting)) }
                    }) {
                        ForEach(store.actings) { Text(verbatim: $0.name).tag($0.translatorId) }
                    }
                }
            }
            menu("ellipsis", L("Ещё")) { settings }
        }
        .glassEffect(.clear.interactive(), in: .capsule)
    }

    @ViewBuilder
    private var settings: some View {
        if store.isSeries, let season = store.season {
            Menu(L("Серии"), image: .hi("film.stack")) {
                Picker(L("Серии"), selection: Binding { store.episode } set: { episode in
                    if let episode { store.send(.episodeSelected(season, episode)) }
                }) {
                    ForEach(season.episodes) { Text(verbatim: FilmScreen.episodeName($0)).tag(MovieEpisode?.some($0)) }
                }
            }
        }
        Picker(selection: Binding { store.quality } set: { store.send(.qualitySelected($0)) }) {
            ForEach(store.movie.getAvailableQualities(), id: \.self) { Text(verbatim: $0).tag($0) }
        } label: {
            Label(L("Качество"), image: "hi.4k.tv")
        }
        .pickerStyle(.menu)
        Picker(selection: $rate) {
            ForEach(PlayerEngine.rates, id: \.self) { value in
                Text(verbatim: value == 1 ? L("Обычная") : "\(value)×").tag(value)
            }
        } label: {
            Label(L("Скорость"), image: "hi.gauge.with.needle")
        }
        .pickerStyle(.menu)
        Picker(selection: Binding { store.timer } set: { store.send(.timerSelected($0)) }) {
            Text(verbatim: L("Выключен")).tag(Int?.none)
            ForEach(store.times, id: \.self) { time in
                Text(verbatim: time == -1 ? L("До конца серии") : time >= 3600 ? L("1 час") : L("\(time / 60) минут")).tag(Int?.some(time))
            }
        } label: {
            Label(L("Таймер сна"), image: "hi.moon.zzz")
        }
        .pickerStyle(.menu)
        Picker(selection: $videoGravity) {
            ForEach(VideoGravity.allCases) { Text($0.localizedKey).tag($0) }
        } label: {
            Label(L("Картинка"), image: "hi.arrow.up.left.and.arrow.down.right.rectangle")
        }
        .pickerStyle(.menu)
    }

    /// The controls stay while a menu is open.
    private func menu(_ icon: String, _ title: String, @ViewBuilder content: () -> some View) -> some View {
        Menu {
            content()
                .onAppear { store.send(.lockMask(true)) }
                .onDisappear { store.send(.unlockMask(true)) }
        } label: {
            Image(hi: icon)
                .font(.system(size: 20))
                .foregroundStyle(.white)
                .frame(width: 46, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func plain(_ icon: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(hi: icon)
                .font(.system(size: 20))
                .foregroundStyle(.white)
                .frame(width: 46, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

private struct AirPlayButton: UIViewRepresentable {
    func makeUIView(context _: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .white
        view.activeTintColor = .systemBlue
        view.prioritizesVideoDevices = true
        return view
    }

    func updateUIView(_: AVRoutePickerView, context _: Context) {}
}

/// A few seconds into a pause: the picture dims and says what's on.
private struct PauseCard: View {
    let store: StoreOf<PlayerFeature>

    var body: some View {
        ZStack(alignment: .leading) {
            Color.black.opacity(0.6).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: store.pauseKicker).font(.system(size: 14)).foregroundStyle(.white.opacity(0.7))
                Text(verbatim: store.name).font(.system(size: 34, weight: .bold)).lineLimit(2)
                Text(verbatim: store.facts.joined(separator: " · ")).font(.system(size: 14)).foregroundStyle(.white.opacity(0.7)).lineLimit(1)
                if let synopsis = store.synopsis {
                    Text(verbatim: synopsis).font(.system(size: 15)).foregroundStyle(.white.opacity(0.85)).lineLimit(4).padding(.top, 4)
                }
            }
            .frame(maxWidth: 480, alignment: .leading)
            .padding(.horizontal, 16)
        }
        .allowsHitTesting(false)
        .transition(.opacity)
    }
}
