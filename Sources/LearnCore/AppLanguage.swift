import Foundation
import Synchronization

/// The language of the app and of all courses. Each course has one content folder per language
/// (`Resources/<curso>/en`, `Resources/<curso>/pt`) and one progress file per language.
public enum AppLanguage: String, CaseIterable, Codable, Sendable, Identifiable {
    case en
    case pt

    public var id: String { rawValue }

    /// Always in the language itself, so someone who can't read the other one finds theirs in the menu.
    public var displayName: String {
        switch self {
        case .en: "English"
        case .pt: "Português (Brasil)"
        }
    }

    public var locale: Locale {
        switch self {
        case .en: Locale(identifier: "en_US")
        case .pt: Locale(identifier: "pt_BR")
        }
    }

    /// `a`, `a e b`, `a, b e c`.
    public func list(_ items: [String]) -> String {
        guard items.count > 1, let last = items.last else { return items.joined() }
        return items.dropLast().joined(separator: ", ") + t(" and ", " e ") + last
    }

    public func t(_ en: String, _ pt: String) -> String {
        self == .pt ? pt : en
    }

    /// UserDefaults key with the user's choice.
    public static let storageKey = "appLanguage"

    private static let live = Mutex<AppLanguage?>(nil)

    /// The language in use, for code that has nobody to ask: the PostgreSQL messages in SQLCore,
    /// built on a connection's queue or in an `errorDescription`. The screens read `\.appLanguage`,
    /// and the models keep the language the app passes them. The app is the one that writes here,
    /// at launch and on every change; before that (in tests), what `resolve` would find holds.
    public static var current: AppLanguage {
        get { live.withLock { $0 } ?? resolve() }
        set { live.withLock { $0 = newValue } }
    }

    /// This run's `-lang`, if any; then the saved choice; without it, the first preferred macOS
    /// language (any `pt` becomes Portuguese, everything else English).
    public static func resolve(launch: AppLanguage? = nil, defaults: UserDefaults = .standard, preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        if let launch { return launch }
        if let raw = defaults.string(forKey: storageKey), let chosen = AppLanguage(rawValue: raw.lowercased()) { return chosen }
        return preferred.first.map(systemDefault(for:)) ?? .en
    }

    /// `pt-BR`, `pt-PT`, `pt` → Portuguese; anything else → English.
    public static func systemDefault(for identifier: String) -> AppLanguage {
        Locale(identifier: identifier).language.languageCode?.identifier == "pt" ? .pt : .en
    }

    /// The localization AppKit uses in the menus it builds itself (Edit, Window, Quit).
    var appleLanguage: String { t("en", "pt-BR") }

    /// Saves the choice. The system menus only follow it on the next launch: AppKit reads
    /// `AppleLanguages` once, when the app starts.
    public func save(defaults: UserDefaults = .standard) {
        defaults.set(rawValue, forKey: Self.storageKey)
        defaults.set([appleLanguage], forKey: "AppleLanguages")
    }

    /// At launch, for `-lang`: the system menus also follow this language in this run, without
    /// saving anything.
    public func applyToSystemMenus(defaults: UserDefaults = .standard) {
        var arguments = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        arguments["AppleLanguages"] = [appleLanguage]
        defaults.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain)
    }
}
