import SwiftUI

// The floating glass sidebar, as in the TV app: the pages run the window's whole width and slide under it.

extension KP {
    static let sidebarWidth: CGFloat = 212
    static let sidebarMargin: CGFloat = 10
    /// How much further right the content starts, on top of the usual gutter.
    static let sidebarInset: CGFloat = 206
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

/// The account at the top, the sections, then the tools.
struct KPSidebar<Tab: Hashable & Identifiable, Header: View, Tools: View>: View {
    let tabs: [Tab]
    let selected: Tab
    let title: (Tab) -> String
    let symbol: (Tab) -> String
    let select: (Tab) -> Void
    @ViewBuilder var header: () -> Header
    @ViewBuilder var tools: () -> Tools

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            header()
                .padding(.bottom, 12)

            ForEach(tabs) { tab in
                Button {
                    select(tab)
                } label: {
                    Label(title(tab), systemImage: symbol(tab))
                }
                .buttonStyle(KPSidebarRowStyle(selected: tab == selected))
            }

            Text(verbatim: "Ещё")
                .font(KP.font(12, .semibold))
                .foregroundStyle(KP.fg55)
                .padding(.leading, 10)
                .padding(.top, 18)
                .padding(.bottom, 4)

            tools()

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.top, 44) // the traffic lights
        .padding(.bottom, 12)
        .frame(width: KP.sidebarWidth)
        .frame(maxHeight: .infinity)
        .background {
            // The window has no title bar: the sidebar's empty parts move it.
            Color.clear
                .contentShape(Rectangle())
                .gesture(WindowDragGesture())
                .allowsWindowActivationEvents(true)
        }
        .kpGlass(in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(KP.sidebarMargin)
    }
}

/// A sidebar's row: the open section is white with dark text.
struct KPSidebarRowStyle: ButtonStyle {
    var selected = false

    func makeBody(configuration: Configuration) -> some View {
        KPHoverable { hover in
            configuration.label
                .labelStyle(KPSidebarLabelStyle())
                .font(KP.font(13.5, selected ? .semibold : .medium))
                .foregroundStyle(selected ? KP.ink : hover ? KP.fg : KP.fg80)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 36)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(selected ? KP.fg : hover ? KP.chip : Color.clear)
                }
                .contentShape(Rectangle())
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .animation(.snappy(duration: 0.15), value: hover)
                .animation(.spring(response: 0.22, dampingFraction: 0.6), value: configuration.isPressed)
        }
    }
}

private struct KPSidebarLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.icon
                .font(.system(size: 11.5, weight: .semibold))
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.gray.opacity(0.25)))
            configuration.title
        }
    }
}

/// «20:48» at the sidebar's top, 24-hour whatever the system's language.
struct KPSidebarClock: View {
    var body: some View {
        TimelineView(.everyMinute) { context in
            Text(context.date, format: .dateTime.hour().minute().locale(Locale(identifier: "ru_RU")))
                .font(KP.font(12, .medium).monospacedDigit())
                .foregroundStyle(KP.fg55)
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
                    Image(systemName: "chevron.left")
                }
                .buttonStyle(KPGlassIconButtonStyle(diameter: 34))
                .keyboardShortcut("[", modifiers: .command)
                .help("Назад")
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
