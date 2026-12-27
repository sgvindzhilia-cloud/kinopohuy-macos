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

/// The picture in a round glass button of the top bar.
struct BarIcon: View {
    let name: String

    var body: some View {
        Picto(name: name, size: 23)
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .contentShape(Circle())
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
            .glassEffect(.regular.interactive(), in: .circle)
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
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel(title)
    }
}
