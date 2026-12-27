import ComposableArchitecture
import SwiftUI

/// The bar at the foot of the tabs: the three sections and the search together in one glass capsule. In the search its
/// field stands over the bar, and alone over the keyboard while you type. Our own, since the system's bar changed its
/// shape from iOS 26 to 27.
struct BottomBar: View {
    @Bindable var store: StoreOf<PhoneFeature>

    @FocusState private var isTyping: Bool

    static let height: CGFloat = 62
    static let fieldHeight: CGFloat = 52
    /// A section's place in the bar: a little air around «Главная», so the bar is as wide as it needs, not as the screen.
    private static let itemWidth: CGFloat = 80
    private static var width: CGFloat { itemWidth * CGFloat(sections.count) + 8 }
    private static let sections: [PhoneFeature.Tab] = [.home, .catalog, .mine, .search]

    /// On the search's own page, not on what was opened from it.
    private var hasField: Bool { store.tab == .search && store.searchPath.isEmpty }

    var body: some View {
        VStack(spacing: 10) {
            if hasField {
                field
                    // As wide as the bar under it; the whole width to type in.
                    .frame(maxWidth: isTyping ? .infinity : Self.width)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
            if !isTyping {
                HStack(spacing: 0) {
                    ForEach(Self.sections, id: \.self) { item($0) }
                }
                .padding(4)
                .frame(height: Self.height)
                .glassEffect(.regular.interactive(), in: .capsule)
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 16)
        // Close to the screen's edge, as the system's; clear of the keyboard while typing.
        .padding(.bottom, isTyping ? 8 : -12)
        .animation(.smooth(duration: 0.3), value: hasField)
        .animation(.smooth(duration: 0.25), value: isTyping)
        .onChange(of: hasField) { _, shown in
            if !shown { isTyping = false }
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
            .frame(width: Self.itemWidth)
            .frame(maxHeight: .infinity)
            .background {
                if selected { Capsule().fill(Color.white.opacity(0.13)) }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Self.title(tab))
        .accessibilityAddTraits(selected ? .isSelected : [])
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
        .frame(height: Self.fieldHeight)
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
