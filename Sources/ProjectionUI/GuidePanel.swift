import LearnUI
import PieceCore
import PieceUI
import ProjectionCore
import SwiftUI

/// The guided path's card: the bet, the calculation that explains it, what to tweak to check and,
/// only then, the technique's name and the invitation to write the piece.
struct GuidePanel: View {
    @Environment(CourseModel.self) private var app
    @Environment(PocketLab.self) private var lab

    private var scene: LabScene { lab.guided }
    private var stage: Int { scene.globe.stage }
    private var checkpoint: Checkpoint? { app.allCheckpoints.first { $0.number == scene.step } }
    private func t(_ en: String, _ pt: String) -> String { app.t(en, pt) }

    private var card: Guide.Card? {
        stage > 0 ? app.guide.card(Guide.globe(stage: stage)) : checkpoint.flatMap { app.guide.card($0.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if stage == 0, scene.step == 10, lab.returned, let back = app.guide.card(Guide.back) {
                GuideCard(card: back, chosen: lab.answers[back.id]) { lab.answer(back.id, $0) } again: { lab.guessAgain(back.id) }
            }
            if let card {
                GuideCard(card: card, chosen: lab.answers[card.id]) { lab.answer(card.id, $0) } again: { lab.guessAgain(card.id) }
                if stage > 0 || lab.answers[card.id] != nil { actions }
            }
        }
    }

    @ViewBuilder private var actions: some View {
        if stage > 0 {
            let answered = lab.answers[Guide.globe(stage: stage)] != nil
            if stage == 4, answered {
                Button(t("Finish and go back to the board", "Concluir e voltar à placa"), systemImage: "checkmark") { lab.leaveGlobe() }
                    .buttonStyle(.borderedProminent)
            } else {
                HStack {
                    Button(t("Back to the board", "Voltar à placa"), systemImage: "arrow.uturn.backward") { lab.leaveGlobe() }
                    Spacer()
                    if answered {
                        Button(t("Next stage", "Próximo estágio"), systemImage: "arrow.right") { lab.move(by: 1) }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
        } else if let checkpoint {
            let solved = app.progress.progress(checkpoint.id).solved
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Button(solved ? t("Open your piece", "Abrir a sua peça") : t("Write the piece", "Escrever a peça"),
                           systemImage: "chevron.left.forwardslash.chevron.right") { app.route = .checkpoint(checkpoint.id) }
                        .buttonStyle(.borderedProminent)
                    if let chapter = checkpoint.chapter {
                        Button(t("Read the explanation", "Ler a explicação"), systemImage: "book") { app.route = .reading(chapter) }
                    }
                }
                HStack {
                    if scene.step == 10 {
                        Button(t("Extra: from map to globe", "Extra: do mapa ao globo"), systemImage: "globe") { lab.enterGlobe() }
                            .help(t("Four optional stages that use your pieces on a sphere", "Quatro estágios opcionais que usam as suas peças numa esfera"))
                    }
                    if scene.step < 13 {
                        Button(t("Next step", "Próxima etapa"), systemImage: "arrow.right") {
                            lab.move(by: 1)
                        }
                    }
                }
            }
        }
    }
}

private struct GuideCard: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let card: Guide.Card
    let chosen: Int?
    let choose: (Int) -> Void
    let again: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(app.t("YOUR GUESS", "SUA APOSTA")).font(Theme.label(10, scale: scale)).tracking(Theme.sectionTracking).foregroundStyle(Theme.secondary)
            Text(card.question).font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
            ForEach(card.order, id: \.self) { index in
                // After the bet the option stops being a button: a disabled button would dim the
                // result's text.
                if chosen == nil {
                    Button { choose(index) } label: { option(index) }.buttonStyle(.plain)
                } else {
                    option(index).accessibilityElement(children: .combine)
                }
            }
            if let chosen {
                Text(chosen == card.answer ? app.t("That is it.", "É isso.") : app.t("That is not it. Here is the math:", "Não é isso. Veja a conta:"))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(chosen == card.answer ? Theme.pass : Theme.warn)
                Text(card.why).font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.prose).fixedSize(horizontal: false, vertical: true)
                Text(app.t("TRY IT", "EXPERIMENTE")).font(Theme.label(10, scale: scale)).tracking(Theme.sectionTracking).foregroundStyle(Theme.secondary)
                ForEach(card.tryThis, id: \.self) { item in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("•").foregroundStyle(Theme.tertiary)
                        Text(item).font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.prose).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text(app.t("This has a name: ", "Isto tem nome: ") + card.name)
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .medium)).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
                Button(app.t("Answer Again", "Responder de novo"), systemImage: "arrow.counterclockwise", action: again)
                    .figureControls()
            }
        }
        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius))
    }

    private func option(_ index: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol(index)).accessibilityRemoveTraits(.isSelected).foregroundStyle(tint(index)).frame(width: 16)
                .accessibilityLabel(verdict(index))
            Text(card.options[index]).foregroundStyle(Theme.prose).multilineTextAlignment(.leading)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 6).padding(.horizontal, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(chosen == index ? Theme.selection : Theme.fill, in: RoundedRectangle(cornerRadius: Theme.rowRadius))
        .contentShape(Rectangle())
    }

    private func verdict(_ index: Int) -> String {
        guard let chosen else { return "" }
        if index == card.answer { return app.t("Right answer", "Resposta certa") }
        return index == chosen ? app.t("Your guess, wrong", "Sua aposta, errada") : ""
    }

    private func symbol(_ index: Int) -> String {
        guard let chosen else { return "circle" }
        if index == card.answer { return "checkmark.circle.fill" }
        return index == chosen ? "xmark.circle.fill" : "circle"
    }

    private func tint(_ index: Int) -> Color {
        guard let chosen else { return Theme.tertiary }
        if index == card.answer { return Theme.pass }
        return index == chosen ? Theme.fail : Theme.tertiary
    }
}
