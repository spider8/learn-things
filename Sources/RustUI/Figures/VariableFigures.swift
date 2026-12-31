import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// The figure of "Variables and mutability".
enum VariableFigures: String, FigureGroup {
    case shadowing = "shadow-vs-mut"

    var body: some View { ShadowFigure() }
}

/// The memory places at each line of the two programs.
nonisolated enum ShadowSteps {
    struct Slot: Equatable {
        /// The place is the same from one step to the next when the `id` is the same.
        let id: Int
        let value: String
        /// The name still leads to this place.
        let visible: Bool
        /// Only exists inside the brace block.
        var inner = false
    }

    struct Step {
        let line: Int
        let slots: [Slot]
        var output = ""
        var fails = false
    }

    static let shadowing = """
    let x = 5;
    let x = x + 1;
    {
        let x = x * 2;
        println!("{x}");
    }
    println!("{x}");
    """

    static func mutating(_ lang: AppLanguage) -> String {
        """
        let mut x = 5;
        x = x + 1;
        println!("{x}");
        x = "\(lang.t("six", "seis"))";
        """
    }

    static let shadowSteps = [
        Step(line: 1, slots: [Slot(id: 0, value: "5", visible: true)]),
        Step(line: 2, slots: [Slot(id: 0, value: "5", visible: false), Slot(id: 1, value: "6", visible: true)]),
        Step(line: 4, slots: [Slot(id: 0, value: "5", visible: false), Slot(id: 1, value: "6", visible: false), Slot(id: 2, value: "12", visible: true, inner: true)]),
        Step(line: 5, slots: [Slot(id: 0, value: "5", visible: false), Slot(id: 1, value: "6", visible: false), Slot(id: 2, value: "12", visible: true, inner: true)], output: "12"),
        Step(line: 6, slots: [Slot(id: 0, value: "5", visible: false), Slot(id: 1, value: "6", visible: true)], output: "12"),
        Step(line: 7, slots: [Slot(id: 0, value: "5", visible: false), Slot(id: 1, value: "6", visible: true)], output: "12\n6"),
    ]

    static let mutSteps = [
        Step(line: 1, slots: [Slot(id: 0, value: "5", visible: true)]),
        Step(line: 2, slots: [Slot(id: 0, value: "6", visible: true)]),
        Step(line: 3, slots: [Slot(id: 0, value: "6", visible: true)], output: "6"),
        Step(line: 4, slots: [Slot(id: 0, value: "6", visible: true)], fails: true),
    ]
}

private struct ShadowFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var mutates = false

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Program", "Programa"), selection: $mutates, options: [(false, lang.t("a new let", "um let de novo")), (true, "mut")])
            SameHeight(mutates, among: [false, true]) { mutates in
                let steps = mutates ? ShadowSteps.mutSteps : ShadowSteps.shadowSteps
                FigureSteps(notes: mutates ? mutNotes : shadowNotes) { step in
                    CodeStage(mutates ? ShadowSteps.mutating(lang) : ShadowSteps.shadowing, line: steps[step].line, fails: steps[step].fails) {
                        VStack(alignment: .leading, spacing: 12) {
                            ZStack(alignment: .topLeading) {
                                frame(ShadowSteps.shadowSteps[2].slots).hidden().accessibilityHidden(true)
                                frame(steps[step].slots)
                            }
                            ZStack(alignment: .topLeading) {
                                FigureOutput("12\n6").hidden().accessibilityHidden(true)
                                FigureOutput(steps[step].output)
                            }
                        }
                    }
                }
            }
        }
    }

    private func frame(_ slots: [ShadowSteps.Slot]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(lang.t("The function's memory", "A memória da função"))
            ForEach(slots, id: \.id) { slot in
                HStack(spacing: 10) {
                    CodeLabel("x", color: slot.visible ? RustInk.data : Theme.secondary, strong: slot.visible)
                    CodeLabel(slot.value, color: slot.visible ? Theme.text : Theme.secondary, size: 14, strong: true)
                        .contentTransition(.numericText())
                        .frame(minWidth: 40 * scale.figureScale)
                        .padding(.vertical, 5)
                        .inkBox(slot.visible ? RustInk.data : Theme.tertiary, lit: slot.visible, dashed: slot.inner)
                    SmallLabel(slot.visible ? lang.t("the current x", "o x de agora") : lang.t("hidden", "escondido"))
                }
                .transition(.scale(scale: 0.85, anchor: .leading).combined(with: .opacity))
                .accessibilityElement(children: .combine)
            }
        }
        .frame(width: 210 * scale.figureScale, alignment: .leading)
    }

    private var shadowNotes: [String] {
        [
            lang.t("`let` makes a place and writes 5 in it.", "O `let` cria um lugar e escreve 5 nele."),
            lang.t("A second `let`, a second place. The first one still holds 5; what it lost is the name.",
                   "Um segundo `let`, um segundo lugar. O primeiro continua com o 5: o que ele perdeu foi o nome."),
            lang.t("Inside the block, a third place. The two outside are untouched.", "Dentro do bloco, um terceiro lugar. Os dois de fora não são tocados."),
            lang.t("Here `x` is the innermost one: 12.", "Aqui `x` é o mais de dentro: 12."),
            lang.t("At the `}` the inner place is gone, and the name goes back to the one outside.", "No `}` o lugar de dentro some, e o nome volta para o de fora."),
            lang.t("`x` is 6 again. Nothing was ever changed: there were three places, each written once.",
                   "`x` é 6 outra vez. Nada foi alterado em momento nenhum: foram três lugares, cada um escrito uma vez."),
        ]
    }

    private var mutNotes: [String] {
        [
            lang.t("`let mut` also makes one place.", "O `let mut` também cria um lugar."),
            lang.t("No `let`, no new place: 6 is written over 5, which is gone.", "Sem `let`, não há lugar novo: o 6 é escrito por cima do 5, que se perde."),
            lang.t("`x` is 6.", "`x` é 6."),
            lang.t("**E0308.** Text does not fit in a place made for an `i32`. `rustc` refuses the whole program because of this line, and the 6 never comes out.",
                   "**E0308.** Um texto não cabe num lugar feito para um `i32`. Por causa desta linha, o `rustc` recusa o programa inteiro, e o 6 nunca sai."),
        ]
    }
}
