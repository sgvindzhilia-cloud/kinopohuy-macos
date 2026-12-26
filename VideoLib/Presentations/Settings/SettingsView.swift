import Sparkle
import SwiftUI

/// Settings, built as System Settings is: the system's sidebar list on the left, a grouped form on the right.
struct SettingsView: View {
    let updater: SPUUpdater

    @Bindable private var ui = AppUI.shared

    var body: some View {
        NavigationSplitView {
            List(selection: Binding<SettingsSection?> { ui.settingsSection } set: { if let section = $0 { ui.settingsSection = section } }) {
                ForEach(SettingsSection.shown) { section in
                    Label(section.title, image: "hi." + section.symbol)
                        .tag(section)
                }
            }
            .listStyle(.sidebar)
            .frame(minWidth: 205)
            .background(KPSidebarWidth(width: 215))
            .navigationSplitViewColumnWidth(min: 200, ideal: 215, max: 260)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Form {
                content
            }
            .formStyle(.grouped)
            .id(ui.settingsSection)
            .navigationTitle(Text(verbatim: ui.settingsSection.title))
        }
        .background {
            // ⌘1…⌘7: straight to a section.
            ForEach(Array(SettingsSection.shown.enumerated()), id: \.element) { index, section in
                Button("") { ui.settingsSection = section }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
            }
            .opacity(0)
        }
        .background(KPToolbarWindow())
        .frame(minWidth: 715, idealWidth: 780, maxWidth: 1240, minHeight: 540, idealHeight: 660, maxHeight: .infinity)
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var content: some View {
        switch ui.settingsSection {
        case .general:
            GeneralSettings()
        case .player:
            PlayerSettings()
        case .recommendations:
            RecommendationsSettings()
        case .downloads:
            DownloadsSettings()
        case .updates:
            UpdatesSettings(updater: updater)
        case .data:
            DataSettings()
        case .about:
            AboutSettings()
        }
    }
}
