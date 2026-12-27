import SwiftUI

// Apart from KP.swift: Kingfisher, imported there, has an ImageResource of its own.
extension ImageResource {
    /// A Hugeicons icon as a plain picture, for system menus: on iOS 27 they leave custom symbols out.
    static func hi(_ name: String) -> ImageResource {
        ImageResource(name: "bar.\(name)", bundle: .main)
    }
}

/// A Hugeicons icon at a given size, in the colour around it.
struct Picto: View {
    let name: String
    let size: CGFloat

    var body: some View {
        Image("bar.\(name)")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }
}

/// The face of a round button of the top bar, its glass included: the same circle in a button, a menu and a link.
struct BarIcon: View {
    let name: String

    static let size: CGFloat = 44

    var body: some View {
        Picto(name: name, size: 23)
            .foregroundStyle(.white)
            .frame(width: Self.size, height: Self.size)
            .contentShape(Circle())
            .glassEffect(.regular.interactive(), in: .circle)
            .fixedSize()
    }
}

/// A round glass button of the top bar, always an icon.
struct BarButton: View {
    let icon: String
    let title: String
    let action: () -> Void

    init(_ icon: String, _ title: String, action: @escaping () -> Void) {
        self.icon = icon
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) { BarIcon(name: icon) }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
    }
}

/// The same circle, opening a menu.
struct BarMenu<Content: View>: View {
    let icon: String
    let title: String
    let content: Content

    init(_ icon: String, _ title: String, @ViewBuilder content: () -> Content) {
        self.icon = icon
        self.title = title
        self.content = content()
    }

    var body: some View {
        Menu { content } label: { BarIcon(name: icon) }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
    }
}

extension View {
    /// A section's first page: its name large, its button at the right, always in the same place and size.
    func kpHeader(_ title: String, @ViewBuilder button: () -> some View) -> some View {
        let trailing = button()
        return safeAreaBar(edge: .top, spacing: 0) {
            HStack(spacing: 12) {
                Text(verbatim: title)
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer(minLength: 0)
                trailing
            }
            .padding(.horizontal, KP.gutter)
            .frame(height: 56)
        }
        .toolbarVisibility(.hidden, for: .navigationBar)
    }
}
