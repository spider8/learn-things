import LearnCore
import LearnUI
import PieceCore
import PieceUI
import ProjectionCore
import SwiftUI

/// Visão geral: as peças em partes, quais já são suas, e por onde seguir.
struct OverviewView: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                PieceHero(app, tagline: app.t(
                    "A drawing engine, from a point on screen to a lit circuit board. You write the pieces in TypeScript, and the projector draws with them.",
                    "Um motor de desenho, de um ponto na tela a uma placa de circuito iluminada. Você escreve as peças em TypeScript, e o projetor desenha com elas."
                ))
                VStack(alignment: .leading, spacing: 20) {
                    ResumeCards(app) {
                        ShortcutCard(
                            course: .projection,
                            symbol: "checkmark.seal.fill",
                            title: app.t("The projector is yours", "O projetor é seu"),
                            text: app.t(
                                "All \(app.allCheckpoints.count) pieces passed every test. Open the Pocket Projector: the whole board is drawn by your code.",
                                "As \(app.allCheckpoints.count) peças passaram em todos os testes. Abra o Projetor de bolso: a placa inteira sai do seu código."
                            ),
                            prominent: true
                        ) { app.route = .pocket }
                    }
                    PieceMap(app.t("Your projector", "O seu projetor"), app: app, selection: Bindable(app).mapPiece)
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

    private var shortcuts: some View {
        VStack(spacing: 12) {
            ShortcutCard(
                course: .projection,
                symbol: "signpost.right",
                title: app.t("Guided path · step \(app.lab.guided.step) of 13", "Percurso guiado · etapa \(app.lab.guided.step) de 13"),
                text: app.t(
                    "One step per piece: guess, see the math on the drawing, and only then write the function.",
                    "Uma etapa por peça: aposte, veja a conta no desenho e só então escreva a função."
                )
            ) { app.route = .guide }
            ForEach(ProjectionPart.allCases, id: \.self) { part in
                PartCard(app, part: app.parts[part.number - 1], number: part.number, symbol: part.symbol, text: part.summary(app.language))
            }
            ShortcutCard(
                course: .projection,
                symbol: "cube",
                title: app.t("Pocket Projector", "Projetor de bolso"),
                text: app.t(
                    "The whole board from the start: orbit it, pick a vertex or a face, and follow its math.",
                    "A placa inteira desde o começo: gire, escolha um vértice ou uma face e siga as contas."
                )
            ) { app.route = .pocket }
        }
    }
}

private extension ProjectionPart {
    var symbol: String {
        switch self {
        case .plane: "scope"
        case .tilt: "square.3.layers.3d"
        case .volume: "shippingbox"
        case .camera: "video"
        case .board: "cpu"
        }
    }

    func summary(_ language: AppLanguage) -> String {
        switch self {
        case .plane: language.t("From a point of the drawing to a pixel of the panel, the line between two points, and a point that moves with the clock.",
                                "De um ponto do desenho a um pixel do painel, a reta entre dois pontos e um ponto que anda com o relógio.")
        case .tilt: language.t("The direction of each axis on screen, the isometric projection and the square on the floor that becomes a diamond.",
                               "A direção de cada eixo na tela, a projeção isométrica e o quadrado do chão que vira losango.")
        case .volume: language.t("Boxes with eight corners and six faces, which faces are turned toward you, and the tone the light gives each one.",
                                 "Caixas de oito cantos e seis faces, quais faces estão viradas para você e o tom que a luz dá a cada uma.")
        case .camera: language.t("Who is looking and from where, the division that makes distant things small, and the cut before the eye.",
                                 "Quem olha e de onde, a divisão que deixa pequeno o que está longe e o corte antes do olho.")
        case .board: language.t("The signal that travels the route between the processor and the memory, at any instant.",
                                "O sinal que percorre a trilha entre o processador e a memória, em qualquer instante.")
        }
    }
}

/// O painel da Visão geral: a peça escolhida no mapa. O botão abre a etapa dela no percurso guiado.
struct OverviewInspector: View {
    @Environment(CourseModel.self) private var app

    var body: some View {
        let piece = app.checkpoint(id: app.mapPiece)
        PieceInspector(app, piece: piece, lab: piece.map { piece in
            PieceAction(title: app.t("See it in the guided path", "Ver no percurso guiado"), symbol: "signpost.right") {
                app.lab.go(to: piece.number)
                app.route = .guide
            }
        })
    }
}
