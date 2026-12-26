import SwiftUI

// The system's own glass sidebar (NavigationSplitView), its rows as in the TV app.

extension EnvironmentValues {
    /// Extra room a page leaves at its left. The system's sidebar already keeps pages clear of itself: 0.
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
    @ViewBuilder var header: () -> Header
    @ViewBuilder var tools: () -> Tools
    @ViewBuilder var account: () -> Account

    var body: some View {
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
        .safeAreaInset(edge: .bottom, spacing: 0) {
            account()
                .padding(10)
        }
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
