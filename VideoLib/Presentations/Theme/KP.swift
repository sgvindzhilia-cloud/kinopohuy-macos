import CoreText
import SwiftUI

/// КиноПохуй's look, shared with the TV app: the system's own colours, type, buttons and Liquid Glass, white for
/// the main action and for what's chosen, no accent colour. Only the icons aren't Apple's (Hugeicons).
enum KP {
    static let bg = Color(nsColor: .windowBackgroundColor)
    static let fg = Color.white
    static let fg80 = Color(nsColor: .labelColor)
    static let fg70 = Color(nsColor: .labelColor)
    static let fg55 = Color(nsColor: .secondaryLabelColor)
    static let fg38 = Color(nsColor: .tertiaryLabelColor)
    static let ink = Color(red: 29 / 255, green: 29 / 255, blue: 29 / 255)
    static let surface = Color(red: 46 / 255, green: 46 / 255, blue: 46 / 255) // #2E2E2E, their buttons
    static let surfaceHigh = Color(red: 58 / 255, green: 58 / 255, blue: 58 / 255)
    static let line = Color(nsColor: .separatorColor)
    static let chip = Color(nsColor: .quaternarySystemFill)
    static let chipStrong = Color(nsColor: .tertiarySystemFill)
    static let good = fg
    static let bad = Color(nsColor: .systemRed)
    static let sun = fg // no accent colour: what was orange is white
    static let sunGradient = LinearGradient(colors: [fg, fg], startPoint: .leading, endPoint: .trailing)

    /// Space between the window's edges and the content.
    static let gutter: CGFloat = 48
    static let topBarHeight: CGFloat = 52
    static let posterRadius: CGFloat = 12
    /// The pixel size a card's picture is decoded at (a 168-pt card at 3×, 2:3, so nothing is lost on Retina), whatever the card's width in the
    /// current size tier: a title's page asks for the same size to show the card's picture at once, from memory.
    static let cardWidth: CGFloat = 168
    static func cardPosterPixels() -> CGSize { CGSize(width: cardWidth * 3, height: cardWidth * 4.5) }

    /// The system font, SF Pro, as everywhere in macOS.
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }
}

// MARK: - Buttons

/// The system's glass button in the app's few shapes: Apple's own sizes, paddings, corners and press. `prominent` is the
/// white one.
private struct KPSystemButton: View {
    let configuration: PrimitiveButtonStyleConfiguration
    var prominent = false
    var size: ControlSize = .large
    var shape: ButtonBorderShape = .capsule
    /// The label's width; nil: its own.
    var width: CGFloat?

    var body: some View {
        styled
            .buttonBorderShape(shape)
            .controlSize(size)
    }

    @ViewBuilder
    private var styled: some View {
        if #available(macOS 26.0, *) {
            if prominent {
                prominentButton.buttonStyle(.glassProminent).tint(.white)
            } else {
                plainButton.buttonStyle(.glass)
            }
        } else {
            if prominent {
                prominentButton.buttonStyle(.borderedProminent).tint(.white)
            } else {
                plainButton.buttonStyle(.bordered)
            }
        }
    }

    private var prominentButton: some View {
        // Its own label: the system would write white on white.
        Button(role: configuration.role, action: configuration.trigger) {
            configuration.label
                .foregroundStyle(KP.ink)
                .fontWeight(.semibold)
                .lineLimit(1)
                .frame(width: width)
        }
    }

    @ViewBuilder
    private var plainButton: some View {
        if let width {
            Button(role: configuration.role, action: configuration.trigger) {
                configuration.label
                    .lineLimit(1)
                    .frame(width: width)
            }
        } else {
            // From the configuration itself, so it also works as a menu's button.
            Button(configuration)
        }
    }
}

/// The main action («Смотреть»); `size` 13 or less asks for the regular size instead of the extra large.
struct KPPrimaryButtonStyle: PrimitiveButtonStyle {
    var size: CGFloat = 15

    func makeBody(configuration: Configuration) -> some View {
        KPSystemButton(configuration: configuration, prominent: true, size: size <= 13 ? .regular : .extraLarge)
            .fixedSize()
    }
}

/// A sheet's action, all of one width: the main one white.
struct KPSheetButtonStyle: PrimitiveButtonStyle {
    var primary = false
    var enabled = true
    var width: CGFloat = 240

    func makeBody(configuration: Configuration) -> some View {
        KPSystemButton(configuration: configuration, prominent: primary, size: .large, width: width - 28)
            .disabled(!enabled)
    }
}

extension View {
    /// A text field's well in a sheet.
    func kpField() -> some View {
        background(KP.chip.opacity(0.55), in: .rect(cornerRadius: 12, style: .continuous))
            .overlay(KP.line, in: .rect(cornerRadius: 12, style: .continuous).stroke(lineWidth: 1))
    }
}

/// Everything else next to it («Подробнее», «В закладки»); `size` 13 or less is the regular size.
struct KPSecondaryButtonStyle: PrimitiveButtonStyle {
    var size: CGFloat = 15

    func makeBody(configuration: Configuration) -> some View {
        KPSystemButton(configuration: configuration, size: size <= 13 ? .regular : .extraLarge)
            .fixedSize()
    }
}

/// A round icon button, and a menu's: always the same glass circle, as tall as the capsules beside it. Not filled: a bare
/// icon that lights up under the pointer.
struct KPIconButtonStyle: ButtonStyle {
    /// nil: as tall as the large capsules.
    var diameter: CGFloat? = nil
    var filled = true
    /// Something is on behind it (a filter): a white circle.
    var active = false

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let diameter = diameter ?? 36
        return KPHoverable { hover in
            configuration.label
                .labelStyle(.iconOnly)
                .font(.system(size: (diameter * 0.44).rounded()))
                .foregroundStyle(active ? KP.ink : KP.fg)
                .frame(width: diameter, height: diameter)
                .contentShape(Circle())
                .background {
                    if active {
                        Circle().fill(.white)
                    } else if !filled, hover {
                        Circle().fill(KP.chip)
                    }
                }
                .viewModifier { view in
                    if filled, !active {
                        view.kpButtonGlass(in: Circle())
                    } else {
                        view
                    }
                }
                .opacity(isEnabled ? 1 : 0.4)
        }
    }
}

/// Several icons in one glass capsule (bookmark, download, share).
struct KPIconGroup<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 0) {
            content()
                .buttonStyle(KPGroupIconStyle())
        }
        .padding(.horizontal, 4)
        .kpButtonGlass(in: Capsule())
    }
}

private struct KPGroupIconStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        KPHoverable { hover in
            configuration.label
                .labelStyle(.iconOnly)
                .font(.system(size: 16))
                .foregroundStyle(hover ? KP.fg : KP.fg80)
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
                .opacity(configuration.isPressed ? 0.6 : 1)
        }
    }
}

/// A menu's glass capsule with a name in it, as tall as the round ones.
struct KPMenuCapsuleStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(KP.font(13, .medium))
            .foregroundStyle(KP.fg)
            .lineLimit(1)
            .padding(.horizontal, 16)
            .frame(height: 36)
            .contentShape(Capsule())
            .kpButtonGlass(in: Capsule())
            .opacity(isEnabled ? 1 : 0.4)
    }
}

/// A choice in a row of choices (voice-over, season, episode, quality): the chosen one is white.
struct KPPill: View {
    let title: String
    /// A quieter second part after the title (a voice-over's popularity «42%», «с рекламой»).
    var detail: String? = nil
    var selected = false
    var dimmed = false
    var progress: Double? = nil
    let action: () -> Void

    var body: some View {
        if selected {
            Button(action: action) { label }
                .buttonStyle(KPPillStyle(selected: true))
        } else {
            Button(action: action) { label }
                .buttonStyle(KPPillStyle(selected: false))
        }
    }

    private var label: some View {
        HStack(spacing: 6) {
            Text(verbatim: title)
            if let detail, !detail.isEmpty {
                Text(verbatim: detail)
                    .monospacedDigit()
                    .opacity(0.55)
            }
        }
        .lineLimit(1)
        .opacity(dimmed && !selected ? 0.5 : 1)
        .overlay(alignment: .bottom) {
            if let progress, progress > 0, !selected {
                GeometryReader { proxy in
                    Capsule()
                        .fill(KP.fg)
                        .frame(width: max(4, proxy.size.width * min(1, progress)), height: 2)
                }
                .frame(height: 2)
                .offset(y: 3)
            }
        }
    }
}

private struct KPPillStyle: PrimitiveButtonStyle {
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        KPSystemButton(configuration: configuration, prominent: selected, size: .large)
            .fixedSize()
    }
}

/// Hover state for button styles (a ButtonStyle can't hold @State itself).
struct KPHoverable<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content
    @State private var hover = false

    var body: some View {
        content(hover).onHover { hover = $0 }
    }
}

// MARK: - Small pieces

/// A small rounded label over a poster or in a line of facts («IMDb 7.8», «16+», «Сериал»).
struct KPBadge: View {
    let text: String
    var color: Color = .black.opacity(0.62)
    var foreground: Color = KP.fg

    var body: some View {
        Text(verbatim: text)
            .font(KP.font(11, .semibold))
            .foregroundStyle(foreground)
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(color))
    }
}

/// A rating in the facts line: the source's name dim, the number bright.
struct KPRatingChip: View {
    let source: String
    let value: String

    @Environment(\.kpMetrics) private var metrics

    var body: some View {
        HStack(spacing: 5) {
            Text(verbatim: source).foregroundStyle(KP.fg55)
            Text(verbatim: value).foregroundStyle(KP.fg)
        }
        .font(KP.font(metrics.facts - 0.5, .semibold))
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(KP.chip))
    }
}

/// The name in white, the mark before it.
struct KPLogo: View {
    var height: CGFloat = 26
    var mark: Image?

    var body: some View {
        HStack(spacing: height * 0.28) {
            if let mark {
                mark
                    .resizable()
                    .interpolation(.high)
                    .frame(width: height, height: height)
                    .foregroundStyle(KP.fg)
            }
            Text(verbatim: AppInfo.name)
            .foregroundStyle(KP.fg)
            .font(KP.font(height * 0.86, .heavy))
            .tracking(-height * 0.02)
        }
    }
}

/// The section heading over a row or a grid.
struct KPSectionTitle: View {
    let title: String
    var count: Int? = nil

    @Environment(\.kpMetrics) private var metrics

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(verbatim: title)
                .font(KP.font(metrics.section, .bold))
                .foregroundStyle(KP.fg)
            if let count {
                Text(verbatim: "\(count)")
                    .font(KP.font(metrics.sectionCount, .medium))
                    .foregroundStyle(KP.fg55)
            }
        }
    }
}

extension View {
    /// The app's background behind a screen.
    func kpScreenBackground() -> some View {
        background(KP.bg.ignoresSafeArea())
    }

    /// A screen under the top bar: no system toolbar or back button (they live in the top bar and in the screen's
    /// own header), the dark scheme, the app's background.
    func kpScreenChrome() -> some View {
        // Not .toolbar(.hidden, for: .windowToolbar): that takes the window's close/minimise buttons with it.
        toolbar(removing: .title)
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
            .navigationBarBackButtonHidden()
            .environment(\.colorScheme, .dark)
            .background(KP.bg)
    }
}

