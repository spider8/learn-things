import Foundation

/// O idioma do app e de todos os cursos. Cada curso tem uma pasta de conteúdo por idioma
/// (`Resources/<curso>/en`, `Resources/<curso>/pt`) e um arquivo de progresso por idioma.
public enum AppLanguage: String, CaseIterable, Codable, Sendable, Identifiable {
    case en
    case pt

    public var id: String { rawValue }

    /// Sempre no próprio idioma, para quem não lê o outro achar o seu no menu.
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

    public func t(_ en: String, _ pt: String) -> String {
        self == .pt ? pt : en
    }

    /// Chave do UserDefaults com a escolha do usuário.
    public static let storageKey = "appLanguage"

    /// O idioma desta execução.
    public static var current: AppLanguage { resolve() }

    /// `-lang en|pt` na linha de comando vale só para aquela execução; depois, a escolha gravada;
    /// sem ela, o primeiro idioma preferido do macOS (qualquer `pt` vira português, o resto inglês).
    public static func resolve(defaults: UserDefaults = .standard, preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        for key in ["lang", storageKey] {
            if let raw = defaults.string(forKey: key), let chosen = AppLanguage(rawValue: raw.lowercased()) { return chosen }
        }
        return preferred.first.map(systemDefault(for:)) ?? .en
    }

    /// `pt-BR`, `pt-PT`, `pt` → português; qualquer outro → inglês.
    public static func systemDefault(for identifier: String) -> AppLanguage {
        Locale(identifier: identifier).language.languageCode?.identifier == "pt" ? .pt : .en
    }

    /// A localização que o AppKit usa nos menus que ele mesmo monta (Editar, Janela, Encerrar).
    var appleLanguage: String { t("en", "pt-BR") }

    /// Grava a escolha. Os menus do sistema só a seguem na próxima abertura: o AppKit lê
    /// `AppleLanguages` uma vez, quando o app começa.
    public func save(defaults: UserDefaults = .standard) {
        defaults.set(rawValue, forKey: Self.storageKey)
        defaults.set([appleLanguage], forKey: "AppleLanguages")
    }

    /// Na abertura: `-lang` também vale para os menus do sistema naquela execução, sem gravar nada.
    public static func applyLaunchArgument(defaults: UserDefaults = .standard) {
        var arguments = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        guard let raw = arguments["lang"] as? String, let lang = AppLanguage(rawValue: raw.lowercased()) else { return }
        arguments["AppleLanguages"] = [lang.appleLanguage]
        defaults.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain)
    }
}
