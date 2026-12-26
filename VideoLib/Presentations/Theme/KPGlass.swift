import SwiftUI

extension View {
    /// The glass of Apple's own player: next to no fill, what's behind it only softened, a hairline of light all round.
    /// Only over a film or its picture, as Apple advises; elsewhere the system's buttons and the regular glass.
    func kpClearGlass<S: InsettableShape>(in shape: S, interactive: Bool = false) -> some View {
        modifier(KPClearGlass(shape: shape, interactive: interactive))
    }

    /// A pill's ground: solid white for the chosen one, glass for the rest.
    @ViewBuilder
    func kpPillGround(selected: Bool = false) -> some View {
        if selected {
            background(Capsule().fill(KP.fg))
        } else {
            kpGlass(in: Capsule())
        }
    }
}

private struct KPClearGlass<S: InsettableShape>: ViewModifier {
    let shape: S
    let interactive: Bool

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            // The system draws all of it: the bending at the edges, the light along them.
            content.glassEffect(interactive ? Glass.clear.interactive() : Glass.clear, in: shape)
        } else {
            content
                .background {
                    shape.fill(.ultraThinMaterial)
                        .opacity(0.5)
                        .environment(\.colorScheme, .dark)
                }
                .overlay {
                    shape.strokeBorder(.white.opacity(0.2), lineWidth: 0.75)
                        .allowsHitTesting(false)
                }
        }
    }
}

extension Image {
    /// An icon from Hugeicons (hugeicons.com, the free MIT set), kept in the asset catalog as «hi.» and the name of the
    /// SF Symbol it stands for. It's a custom symbol, so it follows the font's size and the symbol transitions.
    init(hi name: String) {
        self.init("hi.\(name)")
    }
}

// Liquid Glass (macOS 26 and later) for everything that floats: the top bar's capsules, buttons over pictures, the
// player's controls. Before macOS 26, a dark material in the same shape.

extension View {
    func kpGlass(interactive: Bool = false, tint: Color? = nil) -> some View {
        kpGlass(in: Capsule(), interactive: interactive, tint: tint)
    }

    @ViewBuilder
    func kpGlass<S: Shape>(in shape: S, interactive: Bool = false, tint: Color? = nil) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(interactive ? Glass.regular.tint(tint).interactive() : Glass.regular.tint(tint), in: shape)
        } else {
            background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill((tint ?? .black).opacity(0.25))
                }
                .environment(\.colorScheme, .dark)
            }
        }
    }
}

/// Glass shapes inside blend into each other and morph when they appear or move (macOS 26 and later).
struct KPGlassGroup<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content() }
        } else {
            content()
        }
    }
}

/// A round glass button (the player's controls). diameter nil: the player's transport size for the window
/// (`metrics.playerTransport`). onPress: told when it's held, e.g. to keep the player's controls up while a menu
/// behind the button is open.
struct KPGlassIconButtonStyle: ButtonStyle {
    var diameter: CGFloat? = nil
    var symbolScale: CGFloat = 0.4
    var onPress: ((Bool) -> Void)? = nil

    @Environment(\.kpMetrics) private var metrics

    func makeBody(configuration: Configuration) -> some View {
        let diameter = diameter ?? metrics.playerTransport
        return KPHoverable { hover in
            configuration.label
                .font(.system(size: diameter * symbolScale, weight: .semibold))
                .foregroundStyle(KP.fg)
                .frame(width: diameter, height: diameter)
                .contentShape(Circle())
                .kpClearGlass(in: Circle(), interactive: true)
                .scaleEffect(configuration.isPressed ? 0.9 : hover ? 1.06 : 1)
                .animation(.spring(response: 0.3, dampingFraction: 0.62), value: hover)
                .animation(.spring(response: 0.22, dampingFraction: 0.6), value: configuration.isPressed)
                .onChange(of: configuration.isPressed) { onPress?(configuration.isPressed) }
        }
    }
}

/// A glass capsule with a label («Серии», «Смотреть титры»), as tall as the round ones beside it: its height comes
/// from the window's tier, not from the font, so a row of glass buttons lines up.
struct KPGlassButtonStyle: ButtonStyle {
    /// nil: 13.5, or 13 in a laptop-sized window.
    var size: CGFloat? = nil
    /// nil: the player's transport size.
    var height: CGFloat? = nil
    var onPress: ((Bool) -> Void)? = nil

    @Environment(\.kpMetrics) private var metrics

    func makeBody(configuration: Configuration) -> some View {
        let size = size ?? (metrics.compact ? 13 : 13.5)
        return KPHoverable { hover in
            configuration.label
                .font(KP.font(size, .semibold))
                .foregroundStyle(KP.fg)
                .lineLimit(1)
                .padding(.horizontal, metrics.compact ? 12 : 14)
                .frame(height: height ?? metrics.playerTransport)
                .contentShape(Capsule())
                .kpClearGlass(in: Capsule(), interactive: true)
                .scaleEffect(configuration.isPressed ? 0.95 : hover ? 1.03 : 1)
                .animation(.spring(response: 0.3, dampingFraction: 0.62), value: hover)
                .animation(.spring(response: 0.22, dampingFraction: 0.6), value: configuration.isPressed)
                .onChange(of: configuration.isPressed) { onPress?(configuration.isPressed) }
        }
    }
}

extension View {
    /// The same glass as the system's buttons, for the shapes drawn here.
    @ViewBuilder
    func kpButtonGlass(in shape: some Shape) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect(.regular.interactive(), in: shape)
        } else {
            background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(.white.opacity(0.18), lineWidth: 1))
        }
    }

    /// A menu behind a bare icon: the round glass button.
    func kpGlassMenu(diameter: CGFloat? = nil, active: Bool = false) -> some View {
        menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(KPIconButtonStyle(diameter: diameter, active: active))
            .fixedSize()
    }
}
