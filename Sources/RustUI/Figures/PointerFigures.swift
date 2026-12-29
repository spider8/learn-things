import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// Quem conta os donos de um `Rc`, e o que acontece quando dois se seguram.
enum PointerFigures: String, FigureGroup {
    case counts = "rc-counts"
    case cycle = "rc-cycle"

    var body: some View {
        switch self {
        case .counts: CountsFigure()
        case .cycle: CycleFigure()
        }
    }
}

/// O bloco que um `Rc` aloca: as duas contagens e, junto delas, o valor.
private struct RcBlock: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let value: String
    let strong: Int
    let weak: Int
    var leaked = false

    var body: some View {
        NamedBox("heap", tint: leaked ? Theme.fail : strong > 0 ? RoleInk.owner : nil, dashed: strong == 0) {
            VStack(alignment: .leading, spacing: 5) {
                count(lang.t("strong", "fortes"), strong, tint: RoleInk.owner)
                count(lang.t("weak", "fracos"), weak, tint: RoleInk.shared)
                FieldChip(strong > 0 ? value : lang.t("dropped", "descartado"), tint: strong > 0 ? RoleInk.value : nil, lit: strong > 0)
            }
            .frame(width: 88 * scale.figureScale, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private func count(_ name: String, _ number: Int, tint: Color) -> some View {
        HStack(spacing: 6) {
            Caption(name).frame(width: 40 * scale.figureScale, alignment: .leading)
            Mono("\(number)", size: 16, color: number > 0 ? tint : Theme.secondary, weight: .bold).contentTransition(.numericText())
        }
    }
}

// MARK: A contagem mora com o valor

/// O programa da playlist, linha a linha: quem existe, as contagens e a saída.
nonisolated struct RcCounts: Sendable {
    struct Handle: Identifiable, Equatable, Sendable {
        let name: String
        var isWeak = false
        var id: String { name }
    }

    struct Step: Sendable {
        let line: Int
        let handles: [Handle]
        let output: [String]
        let note: String
        var strong: Int { handles.count { !$0.isWeak } }
        var weak: Int { handles.count(where: \.isWeak) }
    }

    let program: String
    let steps: [Step]
    /// Os nomes, na ordem em que o programa os cria.
    let names: (first: String, second: String, weak: String, inner: String)

    init(_ lang: AppLanguage) {
        let n = (first: lang.t("favorites", "favoritas"), second: lang.t("anas", "da_ana"), weak: lang.t("link", "atalho"), inner: lang.t("bens", "do_rui"))
        names = n
        program = """
        let \(n.first) = Rc::new(Playlist);
        let \(n.second) = Rc::clone(&\(n.first));
        let \(n.weak) = Rc::downgrade(&\(n.first));
        {
            let \(n.inner) = Rc::clone(&\(n.second));
        }
        drop(\(n.first));
        println!("{}", \(n.weak).upgrade().is_some());
        drop(\(n.second));
        println!("{}", \(n.weak).upgrade().is_some());
        """
        let first = Handle(name: n.first), second = Handle(name: n.second), weak = Handle(name: n.weak, isWeak: true), inner = Handle(name: n.inner)
        let gone = lang.t("dropped", "descartada")
        steps = [
            Step(line: 1, handles: [first], output: [], note: lang.t("`Rc::new` allocates one block with the value and, next to it, the two counts. One owner.", "O `Rc::new` aloca um bloco com o valor e, junto dele, as duas contagens. Um dono.")),
            Step(line: 2, handles: [first, second], output: [], note: lang.t("`clone` copies only the pointer and adds one to the strong count.", "O `clone` copia só o ponteiro e soma um na contagem forte.")),
            Step(line: 3, handles: [first, second, weak], output: [], note: lang.t("`downgrade` adds one to the other count. A `Weak` is not an owner.", "O `downgrade` soma um na outra contagem. Um `Weak` não é dono.")),
            Step(line: 5, handles: [first, second, weak, inner], output: [], note: lang.t("A third owner, made from any of the others.", "Um terceiro dono, feito a partir de qualquer um dos outros.")),
            Step(line: 6, handles: [first, second, weak], output: [], note: lang.t("The end of the block drops `\(n.inner)`, and its `drop` subtracts one.", "O fim do bloco descarta `\(n.inner)`, e o `drop` dele subtrai um.")),
            Step(line: 7, handles: [second, weak], output: [], note: lang.t("The one that created the playlist is gone, and it lives on: there is still an owner.", "Quem criou a playlist foi embora, e ela continua viva: ainda há um dono.")),
            Step(line: 8, handles: [second, weak], output: ["true"], note: lang.t("The `Weak` finds the value. `upgrade` gives an `Rc` that lasts only until the end of this line.", "O `Weak` acha o valor. O `upgrade` dá um `Rc` que dura só até o fim desta linha.")),
            Step(line: 9, handles: [weak], output: ["true", gone], note: lang.t("The strong count reached 0: the value is dropped right here. The block stays, because the `Weak` still reads the counts.", "A contagem forte chegou a 0: o valor é descartado aqui mesmo. O bloco fica, porque o `Weak` ainda lê as contagens.")),
            Step(line: 10, handles: [weak], output: ["true", gone, "false"], note: lang.t("`upgrade` sees the 0 and answers `None`. The block is given back when the last `Weak` goes.", "O `upgrade` vê o 0 e responde `None`. O bloco é devolvido quando o último `Weak` for embora.")),
        ]
    }
}

private struct CountsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        let run = RcCounts(lang)
        FigureSteps(notes: run.steps.map(\.note)) { index in
            let step = run.steps[index]
            CodeStage(run.program, line: step.line) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .center, spacing: 40 * scale.figureScale) {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach([run.names.first, run.names.second, run.names.weak, run.names.inner], id: \.self) { name in
                                slot(step.handles.first { $0.name == name })
                            }
                        }
                        RcBlock(value: "Playlist", strong: step.strong, weak: step.weak).linkEnd("block")
                    }
                    .links(step.handles.map { FigureLink($0.name, to: "block", tint: $0.isWeak ? RoleInk.shared : RoleInk.owner, dashed: $0.isWeak) })
                    ZStack(alignment: .topLeading) {
                        FigureOutput(run.steps.last!.output.joined(separator: "\n")).hidden().accessibilityHidden(true)
                        FigureOutput(step.output.joined(separator: "\n"))
                    }
                }
            }
        }
    }

    /// Cada variável tem o seu lugar, e as outras não se mexem quando ela some.
    private func slot(_ handle: RcCounts.Handle?) -> some View {
        ZStack(alignment: .trailing) {
            Color.clear.frame(width: 84 * scale.figureScale, height: 24 * scale.figureScale)
            if let handle {
                FieldChip(handle.name, tint: handle.isWeak ? RoleInk.shared : RoleInk.owner, lit: true)
                    .linkEnd(handle.name)
                    .transition(.opacity)
            }
        }
    }
}

// MARK: Dois que se seguram

/// Uma pasta e um filho que apontam um para o outro, até o bloco acabar.
nonisolated struct RcCycle: Sendable {
    enum Back: String, CaseIterable, Sendable { case strong, weak }

    struct Step: Sendable {
        /// As variáveis de `main` que ainda existem.
        var parentHeld = true
        var childHeld = true
        /// As setas entre os dois.
        var down = false
        var back = false
        /// (fortes, fracos) de cada um.
        var parent = (strong: 1, weak: 0)
        var child = (strong: 1, weak: 0)
        var output: [String] = []
        let note: String
    }

    let steps: [Step]

    init(_ back: Back, _ lang: AppLanguage) {
        let (dropParent, dropChild) = (lang.t("drop parent", "drop pai"), lang.t("drop child", "drop filho"))
        let up = back == .strong ? (strong: 2, weak: 0) : (strong: 1, weak: 1)
        steps = [
            Step(note: lang.t("Two values, each with one owner: a variable in `main`.", "Dois valores, cada um com um dono: uma variável do `main`.")),
            Step(down: true, child: (2, 0), note: lang.t("The parent keeps an `Rc` to the child, which now has two owners.", "O pai guarda um `Rc` para o filho, que passa a ter dois donos.")),
            back == .strong
                ? Step(down: true, back: true, parent: up, child: (2, 0), note: lang.t("The child keeps an `Rc` to the parent. The cycle is closed: 2 and 2.", "O filho guarda um `Rc` para o pai. O ciclo se fechou: 2 e 2."))
                : Step(down: true, back: true, parent: up, child: (2, 0), note: lang.t("The child keeps a `Weak` to the parent. It can reach it, and it doesn't count as an owner.", "O filho guarda um `Weak` para o pai. Ele chega até lá, e não conta como dono.")),
            Step(childHeld: false, down: true, back: true, parent: up, child: (1, 0), note: lang.t("The block ends. The last variable created goes first: the child drops to 1.", "O bloco acaba. A última variável criada sai primeiro: o filho desce para 1.")),
        ] + (back == .strong ? [
            Step(parentHeld: false, childHeld: false, down: true, back: true, parent: (1, 0), child: (1, 0),
                 note: lang.t("The parent drops to 1 too. No count reached 0, no `drop` ran, and nobody in the program can reach these two anymore. They leaked.",
                              "O pai também desce para 1. Nenhuma contagem chegou a 0, nenhum `drop` rodou, e ninguém no programa alcança mais esses dois. Eles vazaram.")),
        ] : [
            Step(parentHeld: false, childHeld: false, down: true, back: true, parent: (0, 1), child: (1, 0), output: [dropParent],
                 note: lang.t("Only the variable owned the parent, and it reaches 0: the parent is dropped, along with the list it holds.", "Só a variável era dona do pai, e ele chega a 0: o pai é descartado, junto com a lista que guarda.")),
            Step(parentHeld: false, childHeld: false, parent: (0, 0), child: (0, 0), output: [dropParent, dropChild],
                 note: lang.t("With the list goes the child's last owner. Both are gone, and nothing leaked.", "Com a lista vai embora o último dono do filho. Os dois saíram, e nada vazou.")),
        ])
    }
}

private struct CycleFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var back = RcCycle.Back.strong

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("The way back", "O caminho de volta"), selection: $back, options: [
                (.strong, lang.t("Way back with Rc", "Volta com Rc")), (.weak, lang.t("Way back with Weak", "Volta com Weak")),
            ])
            SameHeight(back, among: [.strong, .weak]) { back in
                let run = RcCycle(back, lang)
                FigureSteps(notes: run.steps.map(\.note)) { index in
                    let step = run.steps[index], leaked = back == .strong && index == run.steps.count - 1
                    VStack(spacing: 14) {
                        HStack(alignment: .top, spacing: 64 * scale.figureScale) {
                            side("parent", lang.t("parent", "pai"), held: step.parentHeld, count: step.parent, leaked: leaked)
                            side("child", lang.t("child", "filho"), held: step.childHeld, count: step.child, leaked: leaked)
                        }
                        .links(links(step, leaked: leaked))
                        ZStack(alignment: .topLeading) {
                            FigureOutput("drop\ndrop").hidden().accessibilityHidden(true)
                            FigureOutput(step.output.joined(separator: "\n"))
                        }
                    }
                }
            }
        }
    }

    private func links(_ step: RcCycle.Step, leaked: Bool) -> [FigureLink] {
        var links: [FigureLink] = []
        if step.parentHeld { links.append(FigureLink("parent.name", to: "parent", tint: RoleInk.owner, route: .down)) }
        if step.childHeld { links.append(FigureLink("child.name", to: "child", tint: RoleInk.owner, route: .down)) }
        if step.down { links.append(FigureLink("parent.out", to: "child.in", tint: leaked ? Theme.fail : RoleInk.owner, id: "down")) }
        if step.back { links.append(FigureLink("child.out", to: "parent.in", tint: leaked ? Theme.fail : back == .weak ? RoleInk.shared : RoleInk.owner, dashed: back == .weak, route: .back, id: "back")) }
        return links
    }

    private func side(_ id: String, _ name: String, held: Bool, count: (strong: Int, weak: Int), leaked: Bool) -> some View {
        VStack(spacing: 24 * scale.figureScale) {
            FieldChip(name, tint: RoleInk.owner, lit: true).linkEnd("\(id).name").opacity(held ? 1 : 0)
            RcBlock(value: name, strong: count.strong, weak: count.weak, leaked: leaked)
                .linkEnd(id)
                // As duas setas saem de alturas diferentes, para a ida e a volta não se cobrirem.
                .overlay(alignment: .top) { Color.clear.frame(height: 1).linkEnd("\(id).\(id == "parent" ? "out" : "in")").padding(.top, 42 * scale.figureScale) }
                .overlay(alignment: .bottom) { Color.clear.frame(height: 1).linkEnd("\(id).\(id == "parent" ? "in" : "out")").padding(.bottom, 22 * scale.figureScale) }
        }
    }
}
