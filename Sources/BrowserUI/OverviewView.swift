import BrowserCore
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import SwiftUI

/// Visão geral: as peças em partes, quais já são suas, e por onde seguir.
struct OverviewView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                hero
                VStack(alignment: .leading, spacing: 20) {
                    continueCard
                    PieceMap(app.t("Your engine", "O seu motor"), app: app, selection: Bindable(app).mapPiece)
                    StatusLegend()
                    shortcuts
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
        .heroUnderToolbar()
    }

    private var hero: some View {
        PieceHero(app, tagline: app.t(
            "A rendering engine, from markup to pixels. You write the pieces in TypeScript, and every test is checked against what WebKit, Safari's engine, does.",
            "Um motor de renderização, da marcação ao pixel. Você escreve as peças em TypeScript, e cada teste confere com o que o WebKit, o motor do Safari, faz."
        ))
    }

    private var continueCard: some View {
        ResumeCards(app) {
            ShortcutCard(
                course: .browser,
                symbol: "checkmark.seal.fill",
                title: app.t("The engine is yours", "O motor é seu"),
                text: app.t(
                    "All \(app.allCheckpoints.count) pieces passed every test.",
                    "As \(app.allCheckpoints.count) peças passaram em todos os testes."
                ),
                prominent: true
            ) {
                if let last = app.allCheckpoints.last { app.route = .checkpoint(last.id) }
            }
        }
    }

    private var shortcuts: some View {
        VStack(spacing: 12) {
            ForEach(BrowserPart.allCases, id: \.self) { partCard($0) }
        }
    }

    private func partCard(_ part: BrowserPart) -> some View {
        PartCard(app, part: app.parts[part.number - 1], number: part.number, symbol: part.symbol, text: Self.summary(part, app.language))
    }

    static func summary(_ part: BrowserPart, _ language: AppLanguage) -> String {
        switch part {
        case .markup: language.t("From the characters of a page to tokens and a tree, the way a browser reads HTML that never fails.",
                                 "Dos caracteres de uma página aos tokens e à árvore, do jeito que um navegador lê um HTML que nunca dá erro.")
        case .style: language.t("From a style sheet to rules, selectors and the one value of every property, the way WebKit computes style.",
                                "De uma folha de estilo às regras, aos seletores e ao valor único de cada propriedade, do jeito que o WebKit computa o estilo.")
        case .layout: language.t("From styled elements to a tree of boxes, blocks with a place and a size, and text broken into lines the way WebKit breaks it.",
                                 "Dos elementos com estilo a uma árvore de caixas, blocos com lugar e tamanho, e texto partido em linhas do jeito que o WebKit parte.")
        case .pixels: language.t("From laid-out boxes to a list of things to paint, from a click to the element under it, and from a link to the next page.",
                                 "Das caixas montadas a uma lista do que pintar, de um clique ao elemento embaixo dele, e de um link à próxima página.")
        }
    }
}

/// O inspector da Visão geral: a peça escolhida no mapa.
struct OverviewInspector: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        PieceInspector(app, piece: app.checkpoint(id: app.mapPiece))
    }
}
