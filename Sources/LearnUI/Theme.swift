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
    /// Mais discreto que `secondary`: texto que informa algo vai nele.
    public static let tertiary = Color.adaptive(dark: 0x98989D, light: 0x6B6B70, darkHC: 0xB0B0B5, lightHC: 0x545458)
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
    /// Trilho de barras de progresso e pontos pendentes com contraste visível nos dois temas.
    public static let progressTrack = Color.adaptive(dark: 0x3A3A3E, light: 0xC7C7CC, darkHC: 0x636366, lightHC: 0x8E8E93)
    /// Palco azul-noite compartilhado (Rede de bolso, Emissor e Bancada de Parsers).
    public static let stageBackground = Color(hex: 0x0F172A)
    public static let stageBorder = Color.white.opacity(0.14)
    public static let stageWire = Color.white.opacity(0.28)
    public static let stageMuted = Color(hex: 0xA8B5C8)

    /// Cartões sobre o fundo da janela, no raio do macOS 26. Caixas dentro deles usam
    /// `innerRadius`, para os cantos ficarem concêntricos com o padding.
    public static let cardRadius: CGFloat = 14
    public static let innerRadius: CGFloat = 10
    /// Linhas selecionadas, etiquetas e barras: o menor canto do app.
    public static let rowRadius: CGFloat = 6
    /// Fichas pequenas e selos compactos.
    public static let chipRadius: CGFloat = 5

    /// Métricas unificadas de colunas da janela (iguais na Biblioteca e nos 7 cursos).
    public static let sidebarMin: CGFloat = 230
    public static let sidebarIdeal: CGFloat = 270
    public static let sidebarMax: CGFloat = 340
    public static let inspectorMin: CGFloat = 280
    public static let inspectorIdeal: CGFloat = 330
    public static let inspectorMax: CGFloat = 440
    /// Teto horizontal unificado para telas de início e visões gerais.
    public static let overviewMaxWidth: CGFloat = 920
    /// Teto das telas de início feitas de cartões em grade: numa janela larga entra mais uma coluna.
    public static let overviewGridMaxWidth: CGFloat = 1320

    /// Espaçamento padronizado de rótulos em caixa alta.
    public static let sectionTracking: CGFloat = 1.2
    public static let columnTracking: CGFloat = 0.8

    /// O título de um capítulo e o das Boas-vindas, nos cursos que o escalam com o texto. O teto é o
    /// maior tamanho em que "communication" cabe inteira na coluna da menor janela.
    public static func display(_ scale: CGFloat = 1) -> Font { .system(size: max(32 * min(scale, 1.45), minimumSize), weight: .bold) }
    /// O título no alto do painel da direita.
    public static let panelTitle = Font.system(size: 20, weight: .bold)
    public static func panelTitle(_ scale: CGFloat) -> Font { .system(size: max(20 * min(scale, 1.5), minimumSize), weight: .bold) }
    /// Título de página e de seção na fonte do sistema, como no app de referência; a serifa
    /// fica para o texto corrido.
    public static let pageTitle = Font.system(size: 32, weight: .bold)
    public static func pageTitle(_ scale: CGFloat) -> Font { .system(size: max(32 * min(scale, 1.5), minimumSize), weight: .bold) }
    public static let sectionTitle = Font.system(size: 21, weight: .bold)
    public static func sectionTitle(_ scale: CGFloat) -> Font { .system(size: max(21 * scale, minimumSize), weight: .bold) }
    /// Título de um cartão.
    public static let cardTitle = Font.system(size: 13, weight: .semibold)
    public static func cardTitle(_ scale: CGFloat) -> Font { .system(size: max(13 * min(scale, 1.45), minimumSize), weight: .semibold) }
    /// Fonte de interface escalável com piso garantido de `minimumSize` (10 pt).
    public static func scaled(_ base: CGFloat, scale: CGFloat, maxFactor: CGFloat = 1.6, weight: Font.Weight = .regular, design: Font.Design = .default) -> Font {
        .system(size: max(base * min(scale, maxFactor), minimumSize), weight: weight, design: design)
    }
    /// Coluna de leitura: cerca de 70 caracteres por linha na serifa de 17 pt.
    public static let measure: CGFloat = 600
    /// Um bloco largo de capítulo (código, tabela, figura) sai da coluna de leitura até aqui, e só
    /// passa disso, até `wideMaxWidth`, quando o conteúdo dele não cabe.
    public static let wideWidth: CGFloat = 780
    public static let wideMaxWidth: CGFloat = 1240
    /// Teto das telas de laboratório, que ocupam a janela em vez de ficar numa coluna.
    public static let labMaxWidth: CGFloat = 1680
    /// O menor corpo de texto do app: 10 pt é o mínimo do macOS.
    public static let minimumSize: CGFloat = 10

    /// Rótulo em caixa alta e monoespaçado ("CAMADAS", "RESULTADO", "TOKENS").
    public static func label(_ size: CGFloat = 10, scale: CGFloat = 1) -> Font {
        .system(size: max(size * min(scale, 1.4), minimumSize), weight: .semibold, design: .monospaced)
    }
}

/// Cores do código calibradas para ≥ 5,2:1 no claro (mesmo sobre cartões) e ≥ 7,6:1 no escuro,
/// com luminosidades afastadas para leitura daltônica e comentários em contraste pleno.
public enum TokenPalette {
    public static let keyword = Color.adaptive(dark: 0xC7AEFF, light: 0x6B2FB8)
    public static let string = Color.adaptive(dark: 0x8ED99B, light: 0x1E7534)
    public static let number = Color.adaptive(dark: 0xF5B762, light: 0x945200)
    /// `|`, `>`, `&&`, `$(`, `+=`.
    public static let op = Color.adaptive(dark: 0xFF85BC, light: 0xB02767)
    /// Funções e programas: `grep`, `sed`, `awk` no shell.
    public static let identifier = Color.adaptive(dark: 0x78B4FF, light: 0x0E60B5)
    public static let punctuation = Color.adaptive(dark: 0xAEB7C9, light: 0x555E70)
    /// Tipos, e as opções `-n`, `--count` no shell.
    public static let type = Color.adaptive(dark: 0x5CE0D0, light: 0x0A7065)
    /// Comentários de código com contraste >= 5,8:1 sobre cartões claros e >= 7,6:1 no escuro.
    public static let comment = Color.adaptive(dark: 0xAEAAB5, light: 0x5E5E63, darkHC: 0xD1D1D6, lightHC: 0x3A3A3C)
}
