import EditorCore
import LearnCore
import LearnUI
import PieceUI
import SwiftUI

// Part 4: the undo stacks, Vim's tree and the dot.

/// A stacked change: its number and its keys.
private struct ChangeCard: View {
    @Environment(\.textScale) private var scale
    let number: Int
    let keys: String
    var tint = FigureInk.verb
    var dropped = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        HStack(spacing: 7) {
            Text("\(number)")
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
                .foregroundStyle(tint)
            Text(keys)
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                .foregroundStyle(Theme.text)
                .strikethrough(dropped, color: Theme.fail)
                .lineLimit(1)
            Spacer(minLength: 0)
            if dropped { Image(systemName: "trash").font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.fail) }
        }
        .padding(.horizontal, 8)
        .frame(height: 26 * scale.figureScale)
        .background(tint.opacity(dropped ? 0.04 : 0.15), in: shape)
        .overlay(shape.strokeBorder((dropped ? Theme.fail : tint).opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: dropped ? [4, 3] : [])))
        .accessibilityElement(children: .combine)
    }
}

/// The two stacks of a step, with the most recent change on top.
private struct TwoStacks: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let story: HistoryStory
    let step: HistoryStory.Step
    let rows: Int
    let space: Namespace.ID

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            column("done", lang.t("`u` takes from here", "o `u` tira daqui"), step.done, [], FigureInk.verb)
            column("undone", lang.t("`<C-r>` takes from here", "o `<C-r>` tira daqui"), step.undone, step.dropped, FigureInk.motion)
        }
    }

    private func column(_ name: String, _ note: String, _ numbers: [Int], _ dropped: [Int], _ tint: Color) -> some View {
        let height = CGFloat(rows) * 26 * scale.figureScale + CGFloat(rows - 1) * 4
        return FigureTile {
            VStack(alignment: .leading, spacing: 8) {
                VStack(spacing: 4) {
                    ForEach((dropped + numbers).reversed(), id: \.self) { number in
                        ChangeCard(number: number, keys: story.changes[number] ?? "", tint: tint, dropped: dropped.contains(number))
                            .matchedGeometryEffect(id: number, in: space)
                    }
                }
                .frame(height: height, alignment: .bottom)
                Rectangle().fill(tint.opacity(0.6)).frame(height: 2)
                FigureTitle(name, mono: true)
                FigureNote(note)
            }
        }
    }
}

/// `done` and `undone` at each command, up to the instant when redo disappears.
struct UndoStacksFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        FigureSteps(notes: notes, pace: .milliseconds(1800)) { StacksStep(story: .stacks, index: $0) }
    }

    private var notes: [String] {
        [
            lang.t("The text as it was opened. There is nothing to undo.", "O texto como foi aberto. Não há o que desfazer."),
            lang.t("`x` changed the text: one change on top of `done`.", "O `x` mudou o texto: uma mudança no topo de `done`."),
            lang.t("`dw` is another one.", "O `dw` é mais uma."),
            lang.t("And one more `x`. The last change is always on top.", "E mais um `x`. A última mudança fica sempre em cima."),
            lang.t("`u` takes the one on top, puts its text back, and keeps the change on the other side.", "O `u` tira a do topo, devolve o texto dela, e guarda a mudança do outro lado."),
            lang.t("Another `u`, another change across.", "Outro `u`, outra mudança que atravessa."),
            lang.t("`<C-r>` brings back the last one undone.", "O `<C-r>` traz de volta a última desfeita."),
            lang.t("And `u` undoes it again. Nothing is lost so far.", "E o `u` a desfaz de novo. Até aqui, nada se perdeu."),
            lang.t("`D` is a new change. What had been undone started from a text that no longer exists: `undone` empties.", "O `D` é uma mudança nova. O que tinha sido desfeito partia de um texto que não existe mais: `undone` esvazia."),
            lang.t("`<C-r>` finds nothing and beeps. Changes 2 and 3 are gone for good.", "O `<C-r>` não acha nada e apita. As mudanças 2 e 3 se foram de vez."),
        ]
    }
}

private struct StacksStep: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Namespace private var space
    let story: HistoryStory
    let index: Int

    var body: some View {
        let step = story.steps[index]
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Group {
                    if step.keys.isEmpty { FigureNote(lang.t("start", "início")) } else { Keycaps(keys: step.keys, tint: step.beeps ? Theme.fail : FigureInk.verb, size: 15) }
                }
                .frame(width: 76 * scale.figureScale, height: 34 * scale.figureScale, alignment: .trailing)
                EditorSnippet(lines: [step.text], cursor: TextPos(0, step.cursor)).frame(width: 190 * scale.figureScale)
            }
            TwoStacks(story: story, step: step, rows: 3, space: space)
        }
        .frame(maxWidth: 520 * scale.figureScale)
    }
}

/// The same keys in the course's stack and in Vim's tree.
struct UndoTreeFigure: View {
    @Environment(\.appLanguage) private var lang

    var body: some View {
        FigureSteps(notes: notes, pace: .milliseconds(2000)) { TreeStep(index: $0) }
    }

    private var notes: [String] {
        [
            lang.t("The text as it was opened: one state in the tree, two empty stacks.", "O texto como foi aberto: um estado na árvore, duas pilhas vazias."),
            lang.t("The first change. The stack grows, and the tree gets a node below `verde`.", "A primeira mudança. A pilha cresce, e a árvore ganha um nó embaixo de `verde`."),
            lang.t("`u` goes up in the tree. In both, `azul` is one `<C-r>` away.", "O `u` sobe na árvore. Nas duas, `azul` está a um `<C-r>` de distância."),
            lang.t("A new change after the undo. The stack throws `azul` away; the tree opens a branch.", "Uma mudança nova depois do desfazer. A pilha joga `azul` fora; a árvore abre um ramo."),
            lang.t("`g-` goes to the state born before this one, on whatever branch it is: `azul` is back.", "O `g-` vai ao estado que nasceu antes deste, no ramo em que ele estiver: `azul` voltou."),
            lang.t("Another `g-`, and it is the text as it was opened.", "Outro `g-`, e é o texto como foi aberto."),
            lang.t("`g+` goes forward in time: first `azul`.", "O `g+` anda para a frente no tempo: primeiro `azul`."),
            lang.t("And then `rosa`. The three states are still there.", "E depois `rosa`. Os três estados continuam lá."),
        ]
    }
}

private struct TreeStep: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Namespace private var space
    @Namespace private var tree
    let index: Int

    var body: some View {
        let step = UndoTree.steps[index], stack = UndoTree.stack.steps[index]
        let foreign = step.keys.hasPrefix("g")
        VStack(spacing: 12) {
            Group {
                if step.keys.isEmpty { FigureNote(lang.t("start", "início")) } else { Keycaps(keys: step.keys, size: 15) }
            }
            .frame(height: 34 * scale.figureScale)
            TileGrid(minimum: 290) {
                VStack(alignment: .leading, spacing: 8) {
                    title(lang.t("Two stacks, this editor", "Duas pilhas, este editor"), text: stack.text, cursor: stack.cursor)
                    TwoStacks(story: UndoTree.stack, step: stack, rows: 2, space: space)
                    FigureNote(lang.t("the stack has no such key", "a pilha não tem esta tecla"), color: Theme.warn).opacity(foreign ? 1 : 0)
                }
                .opacity(foreign ? 0.6 : 1)
                VStack(alignment: .leading, spacing: 8) {
                    title(lang.t("A tree, Vim", "Uma árvore, o Vim"), text: "cor = " + UndoTree.states[step.state], cursor: nil)
                    nodes(step)
                }
            }
        }
    }

    private func title(_ text: String, text line: String, cursor: Int?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            FigureTitle(text)
            EditorSnippet(lines: [line], cursor: cursor.map { TextPos(0, $0) })
        }
    }

    private func nodes(_ step: UndoTree.Step) -> some View {
        let s = scale.figureScale, spots: [UnitPoint] = [UnitPoint(x: 0.5, y: 0.2), UnitPoint(x: 0.24, y: 0.75), UnitPoint(x: 0.76, y: 0.75)]
        return FigureTile {
            GeometryReader { area in
                let at = { (i: Int) in CGPoint(x: spots[i].x * area.size.width, y: spots[i].y * area.size.height) }
                ZStack {
                    ForEach(1..<3, id: \.self) { child in
                        Path { path in
                            path.move(to: at(UndoTree.parents[child] ?? 0))
                            path.addLine(to: at(child))
                        }
                        .trim(from: 0, to: child < step.born ? 1 : 0)
                        .stroke(FigureInk.verb.opacity(0.45), lineWidth: 2)
                    }
                    ForEach(UndoTree.states.indices, id: \.self) { i in
                        node(i, current: i == step.state).opacity(i < step.born ? 1 : 0).position(at(i))
                    }
                }
            }
            .frame(minHeight: 128 * s)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Tree of texts, now at ", "Árvore de textos, agora em ") + UndoTree.states[step.state])
    }

    private func node(_ index: Int, current: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return HStack(spacing: 6) {
            Text("\(index)").foregroundStyle(FigureInk.verb).fontWeight(.bold)
            Text(UndoTree.states[index]).foregroundStyle(Theme.text)
        }
        .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(Theme.panel, in: shape)
        .overlay(shape.strokeBorder(Theme.tertiary.opacity(0.5)))
        .overlay {
            if current { shape.strokeBorder(FigureInk.verb, lineWidth: 2.5).background(FigureInk.verb.opacity(0.15), in: shape).matchedGeometryEffect(id: "here", in: tree) }
        }
        .fixedSize()
    }
}

/// `verde` three times: the first changes by typing, the others with the dot, from whichever letter
/// the learner picks.
struct DotRepeatsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var inner = false
    @State private var letters = [2, 0, 3]
    /// How many words have changed so far.
    @State private var changed = 0

    private var done: Int { min(photographed ?? changed, 3) }

    var body: some View {
        let words = DotSketch.words(letters, inner: inner)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Command", "Comando"), selection: Binding(get: { inner }, set: { inner = $0; changed = 0 }), options: [(false, "cw"), (true, "ciw")])
            FlowLayout(spacing: 16) {
                ForEach(letters.indices, id: \.self) { i in
                    if i < done { cells(kept: words[i].kept, typed: words[i].typed) } else { fresh(i) }
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { press; restart }
                VStack(spacing: 10) { press; restart }
            }
            FigureNote(told, color: Theme.text, reserving: [starting, repeating, ruined, right], lines: .center).frame(maxWidth: 520)
            InkLegend(items: [(FigureInk.original, lang.t("kept from the old word", "sobra da palavra antiga")), (FigureInk.added, lang.t("typed", "digitado"))])
        }
        .motionSafeAnimation(.smooth(duration: 0.3), value: [done, inner ? 1 : 0] + letters)
    }

    private var command: String { (inner ? "ciw" : "cw") + DotSketch.typed + "<Esc>" }

    /// The dot sits in the middle of the whole command's place: the next click lands on it without
    /// moving the mouse.
    private var press: some View {
        Button { changed += 1 } label: {
            Keycaps(keys: command, size: 15)
                .fixedSize()
                .opacity(done == 0 ? 1 : 0)
                .overlay { if done > 0 { Keycaps(keys: ".", size: 15) } }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(done == 0 ? command : ".")
        .disabled(done == 3)
        .opacity(done == 3 ? 0.4 : 1)
    }

    private var restart: some View {
        Button { changed = 0 } label: { Label(lang.t("Restart", "Recomeçar"), systemImage: "arrow.counterclockwise") }
            .figureControls()
            .disabled(done == 0)
    }

    private var width: CGFloat { (27 * scale.figureScale).rounded() }

    private func cells(kept: String, typed: String) -> some View {
        HStack(spacing: 1) {
            ForEach(Array(kept.enumerated()), id: \.offset) { LetterCell(char: $0.element, tint: FigureInk.original, width: width) }
            ForEach(Array(typed.enumerated()), id: \.offset) { LetterCell(char: $0.element, tint: FigureInk.added, width: width) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(kept + typed)
    }

    /// A word that hasn't changed yet: the clicked letter is where the cursor will be.
    private func fresh(_ index: Int) -> some View {
        HStack(spacing: 1) {
            ForEach(Array(DotSketch.word.enumerated()), id: \.offset) { letter, char in
                Button { letters[index] = letter } label: {
                    LetterCell(char: char, cursor: letter == letters[index] ? (index == done ? .solid : .hollow) : .none, width: width)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(lang.t("word \(index + 1), letter \(letter + 1)", "palavra \(index + 1), letra \(letter + 1)"))
                .accessibilityAddTraits(letter == letters[index] ? .isSelected : [])
            }
        }
    }

    private var starting: String { lang.t("Click a letter in each word to say where the cursor lands, and press the command.", "Clique numa letra de cada palavra para dizer onde o cursor cai, e aperte o comando.") }
    private var repeating: String { lang.t("Now the cursor is on the next word, and the dot repeats the same keys.", "Agora o cursor está na próxima palavra, e o ponto repete as mesmas teclas.") }
    private var ruined: String { lang.t("`cw` goes from the cursor to the end of the word: what was before the cursor stays.", "O `cw` vai do cursor até o fim da palavra: o que estava antes do cursor fica.") }
    private var right: String { lang.t("`ciw` takes the whole word from any letter: the three came out the same.", "O `ciw` leva a palavra inteira a partir de qualquer letra: as três saíram iguais.") }

    private var told: String {
        switch done {
        case 0: starting
        case 1, 2: repeating
        default: inner ? right : ruined
        }
    }
}
