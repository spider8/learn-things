import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// As figuras de "Referências e empréstimos".
enum BorrowFigures: String, FigureGroup {
    case push = "push-moves-the-buffer"
    case lives = "borrow-lifelines"

    var body: some View {
        switch self {
        case .push: PushFigure()
        case .lives: BorrowLivesFigure()
        }
    }
}

// MARK: - O push que muda o bloco de lugar

/// O programa do E0502 e o que aconteceria se ele compilasse. O teste confere o erro no rustc e, numa cópia
/// sem a referência, as capacidades e se o bloco mudou.
nonisolated enum PushSteps {
    static func program(roomy: Bool, _ lang: AppLanguage) -> String {
        let grades = lang.t("grades", "notas"), first = lang.t("first", "primeira")
        return (roomy ? "let mut \(grades) = Vec::with_capacity(4);\n\(grades).extend([7, 9, 4]);\n" : "let mut \(grades) = vec![7, 9, 4];\n") + """
        let \(first) = &\(grades)[0];
        \(grades).push(10);
        println!("{\(first)}");
        """
    }

    static func error(_ lang: AppLanguage) -> String {
        "error[E0502]: cannot borrow `\(lang.t("grades", "notas"))` as mutable because it is also borrowed as immutable"
    }

    static func steps(roomy: Bool, _ lang: AppLanguage) -> [ProgramStep] {
        let grades = lang.t("grades", "notas"), first = lang.t("first", "primeira"), freed = lang.t("freed", "liberado")
        func memory(_ target: String, _ size: String, first pointer: String? = nil, heap: [String]) -> String {
            "main\n  \(grades): -> \(target)  \(size)" + (pointer.map { "\n  \(first): -> \($0)" } ?? "") + "\nheap\n" + heap.map { "  \($0)" }.joined(separator: "\n")
        }
        guard !roomy else {
            return [
                ProgramStep(line: 2, memory: memory("a", "len 3, cap 4", heap: ["a: [7 9 4 _]"]),
                            note: lang.t("Four places reserved, three in use: one to spare.", "Quatro lugares reservados, três em uso: sobra um.")),
                ProgramStep(line: 3, memory: memory("a", "len 3, cap 4", first: "a[0]", heap: ["a: [7 9 4 _]"]),
                            note: lang.t("`first` points into the block, at the 7.", "`primeira` aponta para dentro do bloco, para o 7.")),
                ProgramStep(line: 4, memory: memory("a", "len 4, cap 4", first: "a[0]", heap: ["a: [7 9 4 10]"]),
                            note: lang.t("The 10 goes into the spare place. Nothing moved, and `first` would still be right.", "O 10 vai para o lugar que sobrava. Nada mudou de lugar, e `primeira` continuaria certa.")),
                ProgramStep(line: 4, memory: memory("a", "len 4, cap 4", first: "a[0]", heap: ["a: [7 9 4 10]"]), fails: true,
                            note: lang.t("**E0502** anyway. The capacity is only known at runtime, and the compiler has to refuse whatever *might* move the items.",
                                         "**E0502** do mesmo jeito. A capacidade só se sabe rodando, e o compilador tem de recusar tudo o que *pode* mudar os itens de lugar.")),
            ]
        }
        return [
            ProgramStep(line: 1, memory: memory("a", "len 3, cap 3", heap: ["a: [7 9 4]"]),
                        note: lang.t("Three items in a block with room for exactly three.", "Três itens num bloco em que cabem exatamente três.")),
            ProgramStep(line: 2, memory: memory("a", "len 3, cap 3", first: "a[0]", heap: ["a: [7 9 4]"]),
                        note: lang.t("`first` points into the block, at the 7.", "`primeira` aponta para dentro do bloco, para o 7.")),
            ProgramStep(line: 3, memory: memory("a", "len 3, cap 3", first: "a[0]", heap: ["a: [7 9 4]", "b: [_ _ _ _ _ _]"]),
                        note: lang.t("The 10 does not fit. `push` asks for another block, twice the size.", "O 10 não cabe. O `push` pede outro bloco, com o dobro do tamanho.")),
            ProgramStep(line: 3, memory: memory("b", "len 4, cap 6", first: "a[0]", heap: ["a: [7 9 4]", "b: [7 9 4 10 _ _]"]),
                        note: lang.t("It copies the three, writes the 10, and `grades` starts pointing to the new block.", "Ele copia os três, escreve o 10, e `notas` passa a apontar para o bloco novo.")),
            ProgramStep(line: 3, memory: memory("b", "len 4, cap 6", first: "a", heap: ["a: \(freed)", "b: [7 9 4 10 _ _]"]),
                        note: lang.t("The old block is given back. Nobody told `first`, which still has the old address.", "O bloco antigo é devolvido. Ninguém avisou `primeira`, que continua com o endereço antigo.")),
            ProgramStep(line: 4, memory: memory("b", "len 4, cap 6", first: "a", heap: ["a: \(freed)", "b: [7 9 4 10 _ _]"]), fails: true,
                        note: lang.t("Line 4 would read freed memory. It never gets there: `rustc` refuses line 3, with **E0502**.",
                                     "A linha 4 leria memória devolvida. Não se chega até ela: o `rustc` recusa a linha 3, com **E0502**.")),
        ]
    }
}

private struct PushFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var roomy = false

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Space", "Espaço"), selection: $roomy, options: [
                (false, lang.t("no room left", "sem espaço")), (true, lang.t("one place to spare", "com um lugar sobrando")),
            ])
            SameHeight(roomy, among: [false, true]) { roomy in
                ProgramPlayer(PushSteps.program(roomy: roomy, lang), steps: PushSteps.steps(roomy: roomy, lang))
            }
        }
    }
}

// MARK: - A vida de um empréstimo

/// Quatro programas quase iguais e a vida de cada referência. O teste compila os quatro.
nonisolated enum BorrowLife: CaseIterable {
    case after, before, both, loop

    func program(_ lang: AppLanguage) -> String {
        let grades = lang.t("grades", "notas"), first = lang.t("first", "primeira"), grade = lang.t("grade", "nota")
        let make = "let mut \(grades) = vec![7, 9, 4];"
        let borrow = "let \(first) = &\(grades)[0];", push = "\(grades).push(10);", read = "println!(\"{\(first)}\");"
        return switch self {
        case .after: [make, borrow, push, read].joined(separator: "\n")
        case .before: [make, borrow, read, push].joined(separator: "\n")
        case .both: [make, borrow, read, push, read].joined(separator: "\n")
        case .loop: [make, "for \(grade) in &\(grades) {", "    if *\(grade) == 7 {", "        \(grades).push(1);", "    }", "}"].joined(separator: "\n")
        }
    }

    /// A linha do `push`, onde o empréstimo exclusivo nasce e acaba.
    var push: Int {
        switch self {
        case .after: 3
        case .before, .both, .loop: 4
        }
    }

    /// Da criação ao último uso.
    var borrow: ClosedRange<Int> {
        switch self {
        case .after: 2...4
        case .before: 2...3
        case .both: 2...5
        case .loop: 2...6
        }
    }

    var compiles: Bool { !borrow.contains(push) }
}

private struct BorrowLivesFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var choice = BorrowLife.after

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Program", "Programa"), selection: $choice, options: [
                (.after, lang.t("read after", "ler depois")), (.before, lang.t("read before", "ler antes")),
                (.both, lang.t("read twice", "ler duas vezes")), (.loop, lang.t("in a for", "num for")),
            ])
            ZStack(alignment: .top) {
                ForEach(BorrowLife.allCases, id: \.self) { drawing($0).hidden().accessibilityHidden(true) }
                drawing(choice)
            }
            RustcSays(outcome(choice), reserving: BorrowLife.allCases.map(outcome))
            FigureNote(note(choice), reserving: BorrowLife.allCases.map(note), lines: .center).frame(maxWidth: 560)
        }
        .moves(choice, .smooth(duration: 0.3))
    }

    private func drawing(_ life: BorrowLife) -> some View {
        Lifelines(life.program(lang), lives: [
            Lifeline(life == .loop ? lang.t("grade", "nota") : lang.t("first", "primeira"), from: life.borrow.lowerBound, to: life.borrow.upperBound, kind: .shared),
            Lifeline("push", from: life.push, to: life.push, kind: .exclusive),
        ], clash: life.compiles ? nil : (life.push, "E0502"))
    }

    private func outcome(_ life: BorrowLife) -> RustcSays.Outcome {
        life.compiles ? .compiles(lang.t("Compiles. The two never overlap.", "Compila. Os dois nunca se cruzam.")) : .fails(PushSteps.error(lang))
    }

    private func note(_ life: BorrowLife) -> String {
        switch life {
        case .after: lang.t("The bar of `first` goes down to the `println!`, its last use. `push` needs `&mut`, and falls in the middle of it.",
                            "A barra de `primeira` desce até o `println!`, o último uso. O `push` precisa de `&mut`, e cai no meio dela.")
        case .before: lang.t("The same four lines in another order. The bar ends before the `push`, although `first` is still in scope.",
                             "As mesmas quatro linhas em outra ordem. A barra acaba antes do `push`, embora `primeira` ainda esteja no escopo.")
        case .both: lang.t("One more read after the `push`, and the bar stretches down to it. What counts is the last use, not the first.",
                           "Mais uma leitura depois do `push`, e a barra estica até ela. O que conta é o último uso, e não o primeiro.")
        case .loop: lang.t("The `for` goes back to the reference on every turn, so the last use is always ahead: the bar covers the whole loop.",
                           "O `for` volta à referência a cada volta, e o último uso está sempre adiante: a barra cobre o laço inteiro.")
        }
    }
}
