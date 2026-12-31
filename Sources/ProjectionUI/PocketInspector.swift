import LearnUI
import PieceCore
import PieceUI
import ProjectionCore
import SwiftUI

/// The calculations panel: the chosen point's path, transformation by transformation, the first
/// calculation in which the learner's pieces depart from the reference ones, and whose piece each
/// one in use is.
struct PocketInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(PocketLab.self) private var lab
    @Environment(\.textScale) private var scale
    let guided: Bool

    private func t(_ en: String, _ pt: String) -> String { app.t(en, pt) }
    private var scene: LabScene { lab.scene(guided: guided) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let drawing = lab.drawing {
                    if let expected = lab.expected { comparison(drawing, expected) }
                    ForEach(drawing.trace.indices, id: \.self) { index in section(drawing.trace[index]) }
                    if drawing.trace.isEmpty {
                        Text(t("Mark a point to see its math here.", "Marque um ponto para ver as contas dele aqui."))
                            .foregroundStyle(Theme.secondary)
                    }
                } else if let failure = lab.failure {
                    Text(failure).foregroundStyle(Theme.fail)
                }
                Divider()
                pieces
            }
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
    }

    private func heading(_ text: String) -> some View {
        Text(text.uppercased(with: app.language.locale)).font(Theme.label(10, scale: scale)).tracking(Theme.sectionTracking).foregroundStyle(Theme.secondary)
    }

    private func section(_ section: TraceSection) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            heading(section.title)
            ForEach(section.rows.indices, id: \.self) { index in
                let row = section.rows[index]
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.label).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
                    Text(row.value).font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: row.focus == true ? .semibold : .regular).monospacedDigit())
                        .foregroundStyle(row.focus == true ? Theme.warn : Theme.text)
                        .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder private func comparison(_ drawing: Drawing, _ expected: Drawing) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            heading(t("Your pieces against the reference", "Suas peças contra a referência"))
            if let first = drawing.firstDivergence(from: expected) {
                Text(t("The first difference shows up in ", "A primeira diferença aparece em ") + first.section + (first.label.isEmpty ? "" : " · " + first.label))
                    .font(Theme.scaled(12, scale: scale, maxFactor: 1.4, weight: .semibold)).foregroundStyle(Theme.fail).fixedSize(horizontal: false, vertical: true)
                LabeledContent(t("Yours", "A sua")) { Text(first.mine).monospacedDigit().foregroundStyle(Theme.fail) }
                LabeledContent(t("Reference", "Referência")) { Text(first.expected).monospacedDigit().foregroundStyle(Theme.pass) }
            } else if drawing.looksLike(expected) {
                Label(t("Same drawing, same math.", "O mesmo desenho, as mesmas contas."), systemImage: "checkmark.circle.fill")
                    .foregroundStyle(Theme.pass).font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            } else {
                Label(t("The math shown matches, but the drawing differs. Turn on the reference outline to see where.",
                        "As contas à mostra batem, mas o desenho difere. Ligue o contorno da referência para ver onde."),
                      systemImage: "exclamationmark.circle").foregroundStyle(Theme.warn).font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.innerRadius))
    }

    /// Whose each piece in use is. A solved piece takes the reference one's place, and the learner
    /// can send it back to compare.
    private var pieces: some View {
        VStack(alignment: .leading, spacing: 8) {
            heading(t("Pieces in use", "Peças em uso"))
            ForEach(app.allCheckpoints.filter { !guided || $0.number <= scene.step }) { checkpoint in
                let passing = app.progress.progress(checkpoint.id).passingCode != nil
                let mine = passing && !lab.forced.contains(checkpoint.id)
                HStack(alignment: .firstTextBaseline) {
                    Button("\(checkpoint.number) · \(checkpoint.title)") { app.route = .checkpoint(checkpoint.id) }
                        .buttonStyle(.link).lineLimit(1)
                    Spacer(minLength: 6)
                    if passing {
                        Button(mine ? t("Yours", "Sua") : t("Reference", "Referência")) { lab.toggleReference(checkpoint.id) }
                            .figureControls()
                            .help(mine ? t("Switch this piece to the reference", "Trocar esta peça pela de referência")
                                       : t("Switch this piece back to yours", "Voltar esta peça para a sua"))
                    } else {
                        Text(t("Reference", "Referência")).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.tertiary)
                    }
                }
            }
            Text(t("A piece becomes yours once it passes every test. Until then the projector uses the reference one.",
                   "Uma peça passa a ser sua quando passa em todos os testes. Até lá o projetor usa a de referência."))
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.tertiary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
