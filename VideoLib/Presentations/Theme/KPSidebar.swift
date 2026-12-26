import SwiftUI

// The floating glass sidebar, as in the TV app. Not NavigationSplitView: the system takes the window's toolbar away and
// back as pages open, and with it the sidebar's top and the close buttons jump.

extension KP {
    static let sidebarWidth: CGFloat = 242
    static let sidebarMargin: CGFloat = 8
    /// How much further right the content starts, on top of the usual gutter.
    static let sidebarInset: CGFloat = sidebarMargin + sidebarWidth - 16
}

extension EnvironmentValues {
    /// The room a page leaves at its left for the sidebar; 0 where there is none (the player, other windows).
    @Entry var kpLeadingInset: CGFloat = 0
}

extension View {
    /// The space between the window's edges and the content, clear of the sidebar.
    func kpGutter() -> some View {
        modifier(KPGutter())
    }
}

private struct KPGutter: ViewModifier {
    @Environment(\.kpLeadingInset) private var inset

    func body(content: Content) -> some View {
        content
            .padding(.leading, KP.gutter + inset)
            .padding(.trailing, KP.gutter)
    }
}

/// The sections, the tools under «Ещё», the account at the foot.
struct KPSidebar<Tab: Hashable & Identifiable, Header: View, Tools: View, Account: View>: View {
    let tabs: [Tab]
    let selected: Tab
    let title: (Tab) -> String
    let symbol: (Tab) -> String
    let select: (Tab) -> Void
    /// No close buttons in it then.
    var isFullScreen = false
    @ViewBuilder var header: () -> Header
    @ViewBuilder var tools: () -> Tools
    @ViewBuilder var account: () -> Account

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            KPTrafficLights()
                .frame(height: 16)
                .padding(.leading, 11)
                .opacity(isFullScreen ? 0 : 1)
                .allowsHitTesting(!isFullScreen)
                .frame(height: isFullScreen ? 14 : 46, alignment: .top)
                .padding(.top, isFullScreen ? 0 : 10)
                .clipped()

            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 0) {
                    header()

                    heading(L("Смотреть"))

                    ForEach(tabs) { tab in
                        Button {
                            select(tab)
                        } label: {
                            Label(title(tab), image: "hi." + symbol(tab))
                        }
                        .buttonStyle(KPSidebarRowStyle(selected: tab == selected))
                        .accessibilityAddTraits(tab == selected ? .isSelected : [])
                    }

                    heading(L("Ещё"))
                        .padding(.top, 14)

                    tools()
                }
                .padding(.horizontal, 10)
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)

            account()
                .padding(10)
        }
        .frame(width: KP.sidebarWidth)
        .frame(maxHeight: .infinity)
        .background {
            // The window has no title bar: the sidebar's empty parts move it.
            Color.clear
                .contentShape(Rectangle())
                .gesture(WindowDragGesture())
                .allowsWindowActivationEvents(true)
        }
        .kpGlass(in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(KP.sidebarMargin)
    }

    private func heading(_ text: String) -> some View {
        Text(verbatim: text)
            .font(KP.font(11, .semibold))
            .foregroundStyle(KP.fg55)
            .padding(.leading, 6)
            .frame(height: 28)
    }
}

/// A sidebar's row, on the TV app's measures: 32 pt tall, the open section on the system's blue.
struct KPSidebarRowStyle: ButtonStyle {
    var selected = false

    func makeBody(configuration: Configuration) -> some View {
        KPHoverable { hover in
            configuration.label
                .labelStyle(KPSidebarLabelStyle(selected: selected))
                .font(KP.font(13, .medium))
                .foregroundStyle(selected ? Color.white : KP.fg80)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 32)
                .background {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(selected ? Color(nsColor: .systemBlue) : configuration.isPressed ? KP.chipStrong : hover ? KP.chip : Color.clear)
                }
                .contentShape(Rectangle())
        }
    }
}

private struct KPSidebarLabelStyle: LabelStyle {
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 9) {
            configuration.icon
                .font(.system(size: 16))
                .foregroundStyle(selected ? Color.white : KP.fg55)
                .frame(width: 22)
            configuration.title
        }
    }
}

/// The round glass «Назад» over a page opened from a section.
struct KPBackButton: View {
    let canGoBack: Bool
    let back: () -> Void

    @State private var shown = false

    var body: some View {
        ZStack {
            if shown {
                Button(action: back) {
                    Image(hi: "chevron.left")
                }
                .buttonStyle(KPGlassIconButtonStyle(diameter: 34))
                .keyboardShortcut("[", modifiers: .command)
                .help(L("Назад"))
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .frame(width: 34, height: 34)
        // Its own transaction: the page fade swaps the stack with animations off, which would make it pop.
        .onChange(of: canGoBack, initial: true) {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { shown = canGoBack }
        }
    }
}

/// Gives a window the system's tall toolbar strip even while nothing is in it: the close buttons then stand inside the
/// sidebar and the window gets its large corners, as in the TV app and System Settings.
struct KPToolbarWindow: NSViewRepresentable {
    func makeNSView(context _: Context) -> NSView { Probe() }
    func updateNSView(_: NSView, context _: Context) {}

    private final class Probe: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            DispatchQueue.main.async { @MainActor in
                window.styleMask.insert(.fullSizeContentView)
                window.titlebarAppearsTransparent = true
                window.titlebarSeparatorStyle = .none
                if window.toolbar == nil { window.toolbar = NSToolbar() }
                window.toolbarStyle = .unified
            }
        }
    }
}

/// Keeps a split view's sidebar at least this wide: the system restores whatever width it had, down to one that cuts the
/// names. Put in the sidebar's background.
struct KPSidebarWidth: NSViewRepresentable {
    let width: CGFloat

    func makeNSView(context _: Context) -> NSView { Probe(width: width) }
    func updateNSView(_: NSView, context _: Context) {}

    private final class Probe: NSView {
        let width: CGFloat

        init(width: CGFloat) {
            self.width = width
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder _: NSCoder) { fatalError() }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil else { return }
            DispatchQueue.main.async { @MainActor [weak self] in self?.apply() }
        }

        private func apply() {
            var view = superview
            while let current = view, !(current is NSSplitView) { view = current.superview }
            guard let split = view as? NSSplitView else { return }
            split.autosaveName = nil
            if let item = (split.delegate as? NSSplitViewController)?.splitViewItems.first {
                item.minimumThickness = width
                item.canCollapse = false
            }
            if let first = split.arrangedSubviews.first, first.frame.width < width {
                split.setPosition(width, ofDividerAt: 0)
            }
        }
    }
}

/// Close, minimise and full screen in the sidebar, drawn on the system's measures and colours, so they stay put and always
/// show: the system moves its own about as pages open, and hides copies of them together with its own.
struct KPTrafficLights: View {
    private enum Light: CaseIterable {
        case close, minimize, fullScreen

        var color: Color {
            switch self {
            case .close: Color(.sRGB, red: 1, green: 0.341, blue: 0.4)
            case .minimize: Color(.sRGB, red: 0.98, green: 0.776, blue: 0)
            case .fullScreen: Color(.sRGB, red: 0.212, green: 0.784, blue: 0.365)
            }
        }

        var title: String {
            switch self {
            case .close: L("Закрыть")
            case .minimize: L("Свернуть")
            case .fullScreen: L("Во весь экран")
            }
        }

        /// Its sign, in a unit square.
        func sign(in rect: CGRect) -> Path {
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y) }
            return Path { path in
                switch self {
                case .close:
                    path.move(to: point(0.29, 0.29)); path.addLine(to: point(0.71, 0.71))
                    path.move(to: point(0.71, 0.29)); path.addLine(to: point(0.29, 0.71))
                case .minimize:
                    path.move(to: point(0.22, 0.5)); path.addLine(to: point(0.78, 0.5))
                case .fullScreen:
                    path.move(to: point(0.29, 0.29)); path.addLine(to: point(0.62, 0.29)); path.addLine(to: point(0.29, 0.62)); path.closeSubpath()
                    path.move(to: point(0.71, 0.71)); path.addLine(to: point(0.38, 0.71)); path.addLine(to: point(0.71, 0.38)); path.closeSubpath()
                }
            }
        }
    }

    @State private var hover = false
    @Environment(\.appearsActive) private var appearsActive

    var body: some View {
        HStack(spacing: 9) {
            ForEach(Light.allCases, id: \.self) { light in
                Button {
                    press(light)
                } label: {
                    ZStack {
                        Circle().fill(appearsActive || hover ? light.color : Color.white.opacity(0.16))
                        if hover {
                            let sign = light.sign(in: CGRect(x: 0, y: 0, width: 14, height: 14))
                            if light == .fullScreen {
                                sign.fill(.black.opacity(0.55))
                            } else {
                                sign.stroke(.black.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                            }
                        }
                    }
                    .frame(width: 14, height: 14)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .focusable(false)
                .accessibilityLabel(Text(verbatim: light.title))
            }
        }
        .onHover { hover = $0 }
        .background(KPSystemLightsHider())
    }

    private func press(_ light: Light) {
        guard let window = Windows.videolib.window else { return }
        switch light {
        case .close:
            // Not performClose: that goes through the system's own button, which is hidden.
            if window.delegate?.windowShouldClose?(window) ?? true { window.close() }
        case .minimize: window.miniaturize(nil)
        case .fullScreen:
            // As on the system's: with Option it only zooms.
            if NSEvent.modifierFlags.contains(.option) { window.performZoom(nil) } else { window.toggleFullScreen(nil) }
        }
    }
}

/// Keeps the window's own three buttons hidden, except in full screen: there they are on the strip that comes down with the
/// menu bar.
private struct KPSystemLightsHider: NSViewRepresentable {
    func makeNSView(context _: Context) -> NSView { Probe() }
    func updateNSView(_: NSView, context _: Context) {}

    private final class Probe: NSView {
        private var observers: [any NSObjectProtocol] = []

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            guard let window else { return }

            let names: [Notification.Name] = [
                NSWindow.didBecomeKeyNotification, NSWindow.didResignKeyNotification, NSWindow.didResizeNotification,
                NSWindow.willEnterFullScreenNotification, NSWindow.didExitFullScreenNotification,
            ]
            for name in names {
                observers.append(NotificationCenter.default.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.sync(entering: name == NSWindow.willEnterFullScreenNotification) }
                })
            }
            DispatchQueue.main.async { @MainActor [weak self] in self?.sync(entering: false) }
        }

        private func sync(entering: Bool) {
            guard let window else { return }
            let fullScreen = entering || window.styleMask.contains(.fullScreen)
            for type in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
                window.standardWindowButton(type)?.isHidden = !fullScreen
            }
        }
    }
}
