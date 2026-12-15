import Foundation

/// O que não vem com o macOS e mais de um curso usa: as Command Line Tools da Apple e o Homebrew.
/// Tudo é lido na hora, para valer o que for instalado com o app aberto.
public enum SystemTools {
    /// Sem as Command Line Tools, `/usr/bin/cc`, `clang` e `git` são atalhos que abrem o instalador
    /// da Apple, então quem decide é o clang de verdade.
    public static var hasDeveloperTools: Bool {
        [
            "/Library/Developer/CommandLineTools/usr/bin/clang",
            "/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang",
        ].contains { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// Abre o instalador das Command Line Tools da Apple.
    public static let developerToolsCommand = "xcode-select --install"

    public static var hasHomebrew: Bool {
        ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"].contains { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// O instalador do Homebrew, como o brew.sh manda colar no Terminal. Ele instala também as
    /// Command Line Tools, se faltarem.
    public static let homebrewCommand = #"/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)""#

    /// O que colar no Terminal para instalar `formula` pelo Homebrew, com o próprio Homebrew antes
    /// se ele faltar. Numa linha só, com `&&`: uma segunda linha colada ficaria no buffer do
    /// Terminal e seria lida pelo instalador como a senha ou o Return que ele pede. Logo depois do
    /// instalador o `brew` ainda não está no PATH, daí o caminho inteiro.
    public static func brewInstall(_ formula: String, homebrew: Bool = hasHomebrew) -> String {
        homebrew ? "brew install \(formula)" : homebrewCommand + " && /opt/homebrew/bin/brew install \(formula)"
    }
}
