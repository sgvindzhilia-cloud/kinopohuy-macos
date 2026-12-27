import ComposableArchitecture
import SwiftUI

/// The bar at the foot of the tabs: the three sections together in one glass capsule, the search apart in an
/// oval. In the search the capsule folds into an oval with the section you came from, and the other opens into the field.
/// Our own, since the system's bar changed its shape from iOS 26 to 27.
struct BottomBar: View {
    @Bindable var store: StoreOf<PhoneFeature>

    @FocusState private var isTyping: Bool
    @Namespace private var glass
    /// The section to go back to from the search.
    @State private var section = PhoneFeature.Tab.home

    static let height: CGFloat = 62
    private static let sections: [PhoneFeature.Tab] = [.home, .catalog, .mine]

    var body: some View {
        GlassEffectContainer(spacing: 4) {
            HStack(spacing: 10) {
                if store.tab == .search {
                    oval(section)
                        .glassEffectID("sections", in: glass)
                    field
                        .glassEffectID("search", in: glass)
                } else {
                    HStack(spacing: 0) {
                        ForEach(Self.sections, id: \.self) { item($0) }
                    }
                    .padding(4)
                    .frame(maxWidth: .infinity)
                    .frame(height: Self.height)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .glassEffectID("sections", in: glass)

                    oval(.search)
                        .glassEffectID("search", in: glass)
                }
            }
        }
        .padding(.horizontal, 16)
        // Close to the screen's edge, as the system's; clear of the keyboard while typing.
        .padding(.bottom, isTyping ? 8 : -12)
        .onChange(of: store.tab, initial: true) { _, tab in
            if tab == .search { return }
            section = tab
            isTyping = false
        }
    }

    private func item(_ tab: PhoneFeature.Tab) -> some View {
        let selected: Bool = store.tab == tab
        return Button { open(tab) } label: {
            VStack(spacing: 3) {
                Picto(name: Self.icon(tab), size: 23)
                Text(verbatim: Self.title(tab)).font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(selected ? Color.blue : Color.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if selected { Capsule().fill(Color.white.opacity(0.13)) }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Self.title(tab))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// A section on its own: an oval with its icon and name, like those in the capsule.
    private func oval(_ tab: PhoneFeature.Tab) -> some View {
        Button { open(tab) } label: {
            VStack(spacing: 3) {
                Picto(name: Self.icon(tab), size: 23)
                Text(verbatim: Self.title(tab))
                    .font(.system(size: 10, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize()
            }
            .foregroundStyle(.white)
            .frame(width: 84, height: Self.height)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityLabel(Self.title(tab))
    }

    /// Through the search's own action, so it searches as you type.
    private var query: Binding<String> {
        Binding { store.search.query } set: { store.send(.search(.binding(.set(\.query, $0)))) }
    }

    private var field: some View {
        HStack(spacing: 10) {
            Picto(name: "magnifyingglass", size: 21).foregroundStyle(.white)
            TextField(text: query, prompt: Text(verbatim: L("Фильмы и сериалы"))) {
                Text(verbatim: L("Поиск"))
            }
            .font(.system(size: 17))
            .foregroundStyle(.white)
            .focused($isTyping)
            .submitLabel(.search)
            .autocorrectionDisabled()
            if !store.search.query.isEmpty {
                Button { query.wrappedValue = "" } label: {
                    Picto(name: "xmark", size: 17)
                        .foregroundStyle(.secondary)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(L("Очистить"))
            }
        }
        .padding(.leading, 20)
        .padding(.trailing, 10)
        .frame(maxWidth: .infinity)
        .frame(height: Self.height)
        .contentShape(Capsule())
        .onTapGesture { isTyping = true }
        .glassEffect(.regular.interactive(), in: .capsule)
    }

    /// Another section, or this one's first page if it's the one open.
    private func open(_ tab: PhoneFeature.Tab) {
        if tab == store.tab {
            store.send(.backToRoot)
        } else {
            withAnimation(.smooth(duration: 0.35)) { store.tab = tab }
        }
    }

    private static func title(_ tab: PhoneFeature.Tab) -> String {
        switch tab {
        case .home: L("Главная")
        case .catalog: L("Каталог")
        case .mine: L("Моё")
        case .search: L("Поиск")
        }
    }

    private static func icon(_ tab: PhoneFeature.Tab) -> String {
        switch tab {
        case .home: "house"
        case .catalog: "square.grid.2x2"
        case .mine: "person.fill"
        case .search: "magnifyingglass"
        }
    }
}
