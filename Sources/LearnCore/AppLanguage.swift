import Foundation
import Synchronization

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

    /// `a`, `a e b`, `a, b e c`.
    public func list(_ items: [String]) -> String {
        guard items.count > 1, let last = items.last else { return items.joined() }
        return items.dropLast().joined(separator: ", ") + t(" and ", " e ") + last
    }

    public func t(_ en: String, _ pt: String) -> String {
        self == .pt ? pt : en
    }

    /// Chave do UserDefaults com a escolha do usuário.
    public static let storageKey = "appLanguage"

    private static let live = Mutex<AppLanguage?>(nil)

    /// O idioma em uso, para o código que não tem a quem perguntar: as mensagens do PostgreSQL no
    /// SQLCore, montadas na fila de uma conexão ou num `errorDescription`. As telas leem
    /// `\.appLanguage`, e os modelos guardam o idioma que o app lhes passa. Quem escreve aqui é o
    /// app, na abertura e a cada troca; antes disso (nos testes), vale o que `resolve` acharia.
    public static var current: AppLanguage {
        get { live.withLock { $0 } ?? resolve() }
        set { live.withLock { $0 = newValue } }
    }

    /// O `-lang` desta execução, se houver; depois, a escolha gravada; sem ela, o primeiro idioma
    /// preferido do macOS (qualquer `pt` vira português, o resto inglês).
    public static func resolve(launch: AppLanguage? = nil, defaults: UserDefaults = .standard, preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        if let launch { return launch }
        if let raw = defaults.string(forKey: storageKey), let chosen = AppLanguage(rawValue: raw.lowercased()) { return chosen }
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

    /// Na abertura, para o `-lang`: os menus do sistema também seguem este idioma nesta execução,
    /// sem gravar nada.
    public func applyToSystemMenus(defaults: UserDefaults = .standard) {
        var arguments = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        arguments["AppleLanguages"] = [appleLanguage]
        defaults.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain)
    }
}
