import SwiftUI

/// The Settings window's sections, in the sidebar's order.
enum SettingsSection: String, CaseIterable, Identifiable {
    case general
    case player
    case recommendations
    case downloads
    case updates
    case data
    case about

    /// «Обновления» only where the app updates itself.
    static let shown = allCases.filter { $0 != .updates || AppUpdates.startsUpdater }

    var id: Self {
        self
    }

    var title: String {
        switch self {
        case .general: L("Основное")
        case .player: L("Плеер")
        case .recommendations: L("Рекомендации")
        case .downloads: L("Загрузки")
        case .updates: L("Обновления")
        case .data: L("Данные")
        case .about: L("О программе")
        }
    }

    /// The line under the section's title.
    var subtitle: String {
        switch self {
        case .general: L("Адрес сайта, аккаунт и вид приложения")
        case .player: L("Как открывается, выглядит и звучит видео")
        case .recommendations: L("Что советовать и как узнать ваш вкус. Всё хранится только на этом Mac")
        case .downloads: L("Куда и сколько загружать одновременно")
        case .updates: L("Новые версии приходят сами или по кнопке")
        case .data: L("Кэш картинок, места просмотра и история")
        case .about: ""
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .player: "play.rectangle.fill"
        case .recommendations: "sparkles"
        case .downloads: "arrow.down.circle.fill"
        case .updates: "arrow.triangle.2.circlepath"
        case .data: "internaldrive.fill"
        case .about: "info.circle.fill"
        }
    }
}

// MARK: - Sections and rows

/// A section of the grouped form, with its heading and footnote.
struct SettingsGroup<Content: View>: View {
    var title: String?
    var footer: String?
    @ViewBuilder var content: () -> Content

    var body: some View {
        Section {
            content()
        } header: {
            if let title {
                Text(verbatim: title)
            }
        } footer: {
            if let footer {
                Text(verbatim: footer)
            }
        }
    }
}

/// One setting: its name and a quieter line saying what it does, the control at the right.
struct SettingsRow<Control: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var control: () -> Control

    var body: some View {
        LabeledContent {
            control()
        } label: {
            Text(verbatim: title)
            if let subtitle, !subtitle.isEmpty {
                Text(verbatim: subtitle)
            }
        }
    }
}

/// An on/off setting.
struct SettingsToggle: View {
    let title: String
    var subtitle: String?
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            Text(verbatim: title)
            if let subtitle, !subtitle.isEmpty {
                Text(verbatim: subtitle)
            }
        }
        .toggleStyle(.switch)
    }
}

/// A short line with an icon under a field: what a check found (green), what's wrong (red), or a hint.
struct SettingsStatusLine: View {
    enum Tone {
        case quiet, good, warning, bad
    }

    let text: String
    var symbol: String?
    var tone: Tone = .quiet

    private var color: Color {
        switch tone {
        case .quiet: KP.fg55
        case .good: KP.good
        case .warning: KP.fg80
        case .bad: KP.bad
        }
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let symbol {
                Image(hi: symbol)
                    .font(.system(size: 11.5, weight: .semibold))
            }

            Text(verbatim: text)
                .font(KP.font(12.5, .medium))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(color)
    }
}
