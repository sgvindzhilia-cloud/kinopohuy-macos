import AppKit
import SwiftUI

// A picture of the poster cards, the search field and the glass buttons with made-up titles, for the build's log.
@main
struct Sample: App {
    @NSApplicationDelegateAdaptor(Delegate.self) private var delegate

    var body: some Scene {
        WindowGroup {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 8) {
                    KPTrafficLights()
                    Text("Поиск").foregroundStyle(KP.fg55)
                    Spacer()
                }
                .padding(.horizontal, 14).frame(height: 40).kpGlass(in: Capsule())
                HStack(spacing: 18) {
                    KPPosterCard(title: "Северный маяк", subtitle: "2026 · Драмы", rank: 1, rating: "7.8") { fill(.blue, .white) }
                    KPPosterCard(title: "Очень длинное название одного сериала", subtitle: "2025 · Фантастика", rating: "8.1") { fill(.orange, .purple) }
                    KPPosterCard(title: "Туман", subtitle: "2024 · Триллеры", kind: "Сериал", progress: 0.4) { fill(.gray, .white) }
                    KPPosterCard(title: "Комедии", kind: "128", width: 240, aspect: 0.6) { fill(.red, .yellow) }
                }
                HStack(spacing: 12) {
                    Button("Смотреть") {}.buttonStyle(KPPrimaryButtonStyle())
                    Button("Подробнее") {}.buttonStyle(KPSecondaryButtonStyle())
                    Menu { Button("А") {} } label: { Image(systemName: "ellipsis") }.kpGlassMenu()
                    KPPill(title: "Выбрано", selected: true) {}
                    KPPill(title: "Дубляж", detail: "42%") {}
                }
            }
            .padding(30)
            .frame(width: 960, height: 520)
            .background(LinearGradient(colors: [KP.bg, Color(red: 0.3, green: 0.2, blue: 0.1)], startPoint: .leading, endPoint: .trailing))
            .environment(\.kpMetrics, .compact)
            .preferredColorScheme(.dark)
        }
    }

    private func fill(_ a: Color, _ b: Color) -> some View {
        LinearGradient(colors: [a, b], startPoint: .top, endPoint: .bottom)
    }
}

final class Delegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
}

extension View {
    // As in VideoLib/Utils/View.swift, which needs the app's packages.
    func viewModifier(@ViewBuilder body: (_ content: Self) -> some View) -> some View { body(self) }
}

enum AppInfo { static let name = "Setria" }
extension NSApplication { func terminateClosingSheets() { terminate(nil) } }

enum Windows { case videolib; @MainActor var window: NSWindow? { NSApp.windows.first } }
