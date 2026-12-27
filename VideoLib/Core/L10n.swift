#if os(macOS)
    import AppKit
#endif
import Foundation

/// The interface's language, chosen in Settings → «Основное»; it takes effect at the next launch. What comes from the
/// site (names, descriptions, genres) stays as the site writes it.
enum AppLanguage: String, CaseIterable, Identifiable {
    case russian = "ru"
    case english = "en"

    var id: String { rawValue }

    /// In its own language, as in System Settings.
    var name: String {
        switch self {
        case .russian: "Русский"
        case .english: "English"
        }
    }

    private static let key = "app_language"

    /// The one this launch runs in.
    static let current: AppLanguage = chosen

    /// The one picked; Russian until then.
    static var chosen: AppLanguage {
        UserDefaults.standard.string(forKey: key).flatMap(AppLanguage.init(rawValue:)) ?? .russian
    }

    /// Keeps the pick; the system's own menus and panels follow it through AppleLanguages.
    static func choose(_ language: AppLanguage) {
        UserDefaults.standard.set(language.rawValue, forKey: key)
        UserDefaults.standard.set([language.rawValue], forKey: "AppleLanguages")
    }

    #if os(macOS)
    @MainActor
    static func relaunch() {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { _, error in
            guard error == nil else { return }
            Task { @MainActor in NSApp.terminateClosingSheets() }
        }
    }
    #endif
}

/// An interface text, written in Russian where it's used: `L("Осталось \(minutes) мин")`. In English it's looked up in
/// English.json, with «%@» for each inserted value; a text missing there stays Russian.
nonisolated func L(_ text: LocalText) -> String {
    guard AppLanguage.current == .english, let english = LocalText.english[text.key] else { return text.russian }
    let parts = english.components(separatedBy: "%@")
    var result = parts[0]
    for (index, part) in parts.dropFirst().enumerated() {
        result += (index < text.values.count ? text.values[index] : "") + part
    }
    return result
}

nonisolated struct LocalText: ExpressibleByStringInterpolation {
    let key: String
    let russian: String
    let values: [String]

    init(stringLiteral value: String) {
        key = value
        russian = value
        values = []
    }

    init(stringInterpolation: StringInterpolation) {
        key = stringInterpolation.key
        russian = stringInterpolation.russian
        values = stringInterpolation.values
    }

    struct StringInterpolation: StringInterpolationProtocol {
        var key = ""
        var russian = ""
        var values: [String] = []

        init(literalCapacity _: Int, interpolationCount _: Int) {}

        mutating func appendLiteral(_ literal: String) {
            key += literal
            russian += literal
        }

        mutating func appendInterpolation(_ value: some Any) {
            let text = String(describing: value)
            key += "%@"
            russian += text
            values.append(text)
        }
    }

    static let english: [String: String] = {
        guard let url = Bundle.main.url(forResource: "English", withExtension: "json"), let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String: String].self, from: data)) ?? [:]
    }()
}
