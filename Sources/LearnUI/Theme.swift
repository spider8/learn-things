import AppKit
import SwiftUI

/// Cores e tipos comuns aos cursos. Cada cor tem versão clara, escura e de alto contraste; os
/// textos passam de 4,5:1 sobre o fundo da janela e dos cartões nas duas aparências. O que um
/// curso tem de seu (a cor de destaque, o trilho, o título das telas) fica numa extensão no
/// `Theme.swift` dele; um valor só entra aqui se é igual em todos os cursos que o usam.
public enum Theme {
    public static let text = Color.adaptive(dark: 0xECECEE, light: 0x1D1D1F, darkHC: 0xFFFFFF, lightHC: 0x000000)
    public static let prose = Color.adaptive(dark: 0xE4E4E6, light: 0x2C2C2E, darkHC: 0xFFFFFF, lightHC: 0x000000)
    public static let secondary = Color.adaptive(dark: 0xB0B0B5, light: 0x636366, darkHC: 0xD1D1D6, lightHC: 0x3A3A3C)
    /// Para o que acompanha um texto principal: unidades, separadores, números de linha.
    /// Não passa de 4,5:1 sobre cartões: texto que informa algo vai em `secondary`.
    public static let tertiary = Color.adaptive(dark: 0x98989D, light: 0x7A7A80, darkHC: 0xB0B0B5, lightHC: 0x545458)
    public static let link = Color.adaptive(dark: 0x7DB2FF, light: 0x0058C7, darkHC: 0xA8CBFF, lightHC: 0x003F99)
    /// Fundo opaco do editor de código e da margem de números.
    public static let panel = Color.adaptive(dark: 0x1A1A1C, light: 0xFFFFFF)
    /// Fundos que podem cair no painel translúcido: um véu, e não uma cor opaca.
    public static let fill = Color(nsColor: .veil(0.05, highContrast: 0.1))
    /// Linha escolhida numa lista dentro do painel, no cinza neutro da barra lateral.
    public static let selection = Color(nsColor: .veil(0.09, highContrast: 0.18))
    public static let hairline = Color(nsColor: .veil(0.08, highContrast: 0.35))
    /// Fundo de `código` no meio do texto.
    public static let inlineCode = Color(nsColor: .veil(0.09, highContrast: 0.16))
    public static let pass = Color.adaptive(dark: 0x5BC98A, light: 0x1A7A43, darkHC: 0x7DDCA4, lightHC: 0x0F5C30)
    public static let fail = Color.adaptive(dark: 0xFF847D, light: 0xC4302B, darkHC: 0xFFA19B, lightHC: 0x9E1F1A)
    public static let warn = Color.adaptive(dark: 0xF2B15C, light: 0x9A5800, darkHC: 0xFFC97F, lightHC: 0x7A4500)

    /// Cartões sobre o fundo da janela, no raio do macOS 26. Caixas dentro deles usam
    /// `innerRadius`, para os cantos ficarem concêntricos com o padding.
    public static let cardRadius: CGFloat = 14
    public static let innerRadius: CGFloat = 10
    /// Linhas selecionadas, etiquetas e barras: o menor canto do app.
    public static let rowRadius: CGFloat = 6

    /// O título de um capítulo e o das Boas-vindas, nos cursos que o escalam com o texto.
    public static func display(_ scale: CGFloat = 1) -> Font { .system(size: 32 * scale, weight: .bold) }
    /// O título no alto do painel da direita.
    public static let panelTitle = Font.system(size: 20, weight: .bold)
    /// Título de página e de seção na fonte do sistema, como no app de referência; a serifa
    /// fica para o texto corrido.
    public static let pageTitle = Font.system(size: 32, weight: .bold)
    public static let sectionTitle = Font.system(size: 21, weight: .bold)
    /// Título de um cartão.
    public static let cardTitle = Font.system(size: 13, weight: .semibold)
    /// Coluna de leitura: cerca de 70 caracteres por linha na serifa de 17 pt.
    public static let measure: CGFloat = 600
    /// O menor corpo de texto do app: 10 pt é o mínimo do macOS.
    public static let minimumSize: CGFloat = 10

    /// Rótulo em caixa alta e monoespaçado ("CAMADAS", "RESULTADO", "TOKENS").
    public static func label(_ size: CGFloat = 10) -> Font {
        .system(size: max(size, minimumSize), weight: .semibold, design: .monospaced)
    }
}

/// Cores do código: as do Parsers no escuro, e uma versão para o fundo branco. Cada papel tem a
/// mesma cor em todos os cursos; cada linguagem só usa os papéis que o realce dela produz.
public enum TokenPalette {
    public static let keyword = Color.adaptive(dark: 0xBEA4FF, light: 0x7B3FC4)
    public static let string = Color.adaptive(dark: 0x8FD49A, light: 0x2E7D32)
    public static let number = Color.adaptive(dark: 0xF2B15C, light: 0x9A5800)
    /// `|`, `>`, `&&`, `$(`, `+=`.
    public static let op = Color.adaptive(dark: 0xF681B4, light: 0xB0336B)
    /// Funções e programas: `grep`, `sed`, `awk` no shell.
    public static let identifier = Color.adaptive(dark: 0x86AEFF, light: 0x1F5FBF)
    public static let punctuation = Color.adaptive(dark: 0xA9B2C4, light: 0x5B6478)
    /// Tipos, e as opções `-n`, `--count` no shell.
    public static let type = Color.adaptive(dark: 0x58D3C4, light: 0x0B7A6E)
}
