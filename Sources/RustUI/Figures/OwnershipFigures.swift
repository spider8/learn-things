import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// As figuras de "Ownership".
enum OwnershipFigures: String, FigureGroup {
    case lines = "ownership-line-by-line"
    case doubleFree = "double-free"

    var body: some View {
        switch self {
        case .lines: OwnershipFigure()
        case .doubleFree: DoubleFreeFigure()
        }
    }
}

// MARK: - A posse, linha a linha

/// Os dois programas da figura e a memória depois de cada linha. O teste roda uma cópia deles que imprime os
/// endereços e a saída, e confere os dois.
nonisolated enum OwnershipSteps {
    static func strings(_ lang: AppLanguage) -> String {
        lang == .pt ? """
        fn main() {
            let s1 = String::from("olá");
            let s2 = s1;
            let s3 = s2.clone();
            imprimir(s2);
            println!("{s3}");
        }
        fn imprimir(texto: String) {
            println!("{texto}");
        }
        """ : """
        fn main() {
            let s1 = String::from("café");
            let s2 = s1;
            let s3 = s2.clone();
            show(s2);
            println!("{s3}");
        }
        fn show(text: String) {
            println!("{text}");
        }
        """
    }

    static func numbers(_ lang: AppLanguage) -> String {
        let double = lang.t("double", "dobrar")
        return """
        fn main() {
            let a = 5;
            let b = a;
            \(double)(b);
            println!("{a} {b}");
        }
        fn \(double)(n: i32) {
            println!("{}", n * 2);
        }
        """
    }

    static func stringSteps(_ lang: AppLanguage) -> [ProgramStep] {
        let word = lang.t("café", "olá")
        let bytes = lang == .pt ? "[o l C3 A1]" : "[c a f C3 A9]"
        let size = lang == .pt ? "len 4, cap 4" : "len 5, cap 5"
        let function = lang.t("show", "imprimir"), parameter = lang.t("text", "texto")
        let moved = lang.t("moved", "movido"), freed = lang.t("freed", "liberado"), dropped = lang.t("dropped", "descartado")
        func main(_ s1: String, _ s2: String? = nil, _ s3: String? = nil) -> String {
            "main\n  s1: \(s1)" + (s2.map { "\n  s2: \($0)" } ?? "") + (s3.map { "\n  s3: \($0)" } ?? "")
        }
        let a = "-> a  \(size)", b = "-> b  \(size)"
        return [
            ProgramStep(line: 2, memory: main(a) + "\nheap\n  a: \(bytes)", output: "",
                        note: lang.t("`s1` owns the bytes on the heap. The `é` takes two of them, `C3` and `A9`.",
                                     "`s1` é o dono dos bytes no heap. O `á` ocupa dois, `C3` e `A1`.")),
            ProgramStep(line: 3, memory: main(moved, a) + "\nheap\n  a: \(bytes)", output: "",
                        note: lang.t("Three numbers copied: pointer, `len`, `cap`. The bytes did not leave their place; the owner is now `s2`.",
                                     "Três números copiados: ponteiro, `len` e `cap`. Os bytes não saíram do lugar; o dono agora é `s2`.")),
            ProgramStep(line: 4, memory: main(moved, a, b) + "\nheap\n  a: \(bytes)\n  b: \(bytes)", output: "",
                        note: lang.t("`clone` asks for another block and copies the bytes. Two blocks, two owners.",
                                     "O `clone` pede outro bloco e copia os bytes. Dois blocos, dois donos.")),
            ProgramStep(line: 5, memory: main(moved, moved, b) + "\n\(function)\n  \(parameter): \(a)\nheap\n  a: \(bytes)\n  b: \(bytes)", output: "",
                        note: lang.t("The call is one more move: the parameter `text` becomes the owner, in a new frame.",
                                     "A chamada é mais um move: o parâmetro `texto` vira o dono, num quadro novo.")),
            ProgramStep(line: 9, memory: main(moved, moved, b) + "\n\(function)\n  \(parameter): \(a)\nheap\n  a: \(bytes)\n  b: \(bytes)", output: word,
                        note: lang.t("`show` uses what it owns.", "`imprimir` usa o que é dela.")),
            ProgramStep(line: 10, memory: main(moved, moved, b) + "\nheap\n  a: \(freed)\n  b: \(bytes)", output: word,
                        note: lang.t("The function ends, its frame goes away, and the owner in it takes the block along: `drop` gives the bytes back here.",
                                     "A função acaba, o quadro some, e o dono que estava nele leva o bloco junto: é aqui que o `drop` devolve os bytes.")),
            ProgramStep(line: 6, memory: main(moved, moved, b) + "\nheap\n  a: \(freed)\n  b: \(bytes)", output: "\(word)\n\(word)",
                        note: lang.t("The clone has nothing to do with the other one: `s3` is still valid.", "O clone não tem nada com o outro: `s3` continua valendo.")),
            ProgramStep(line: 7, memory: main(moved, moved, dropped) + "\nheap\n  a: \(freed)\n  b: \(freed)", output: "\(word)\n\(word)",
                        note: lang.t("End of `main`: `s3` gives its block back. `s1` and `s2` give nothing back, because they own nothing. Two blocks, two `drop`s.",
                                     "Fim do `main`: `s3` devolve o bloco dele. `s1` e `s2` não devolvem nada, porque não são donos de nada. Dois blocos, dois `drop`.")),
        ]
    }

    static func numberSteps(_ lang: AppLanguage) -> [ProgramStep] {
        let function = lang.t("double", "dobrar")
        return [
            ProgramStep(line: 2, memory: "main\n  a: 5", output: "", note: lang.t("An `i32` lives entirely in the frame. There is no heap here.", "Um `i32` mora inteiro no quadro. Não há heap aqui.")),
            ProgramStep(line: 3, memory: "main\n  a: 5\n  b: 5", output: "",
                        note: lang.t("The four bytes are copied, and that is the whole number. Nothing is left shared, so `a` stays valid.",
                                     "Os quatro bytes são copiados, e eles são o número inteiro. Nada fica dividido, e por isso `a` continua valendo.")),
            ProgramStep(line: 4, memory: "main\n  a: 5\n  b: 5\n\(function)\n  n: 5", output: "", note: lang.t("The parameter is a third copy.", "O parâmetro é uma terceira cópia.")),
            ProgramStep(line: 8, memory: "main\n  a: 5\n  b: 5\n\(function)\n  n: 5", output: "10", note: lang.t("`double` works on its own copy.", "`dobrar` trabalha na cópia dela.")),
            ProgramStep(line: 9, memory: "main\n  a: 5\n  b: 5", output: "10", note: lang.t("The frame goes away. There is nothing to give back.", "O quadro some. Não há nada para devolver.")),
            ProgramStep(line: 5, memory: "main\n  a: 5\n  b: 5", output: "10\n5 5", note: lang.t("Both are still valid. No name was ever crossed out.", "Os dois ainda valem. Nenhum nome foi riscado.")),
        ]
    }
}

private struct OwnershipFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var numbers = false

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Program", "Programa"), selection: $numbers, options: [(false, lang.t("with a String", "com String")), (true, lang.t("with an i32", "com i32"))])
            SameHeight(numbers, among: [false, true]) { numbers in
                ProgramPlayer(numbers ? OwnershipSteps.numbers(lang) : OwnershipSteps.strings(lang), steps: numbers ? OwnershipSteps.numberSteps(lang) : OwnershipSteps.stringSteps(lang))
            }
        }
    }
}

// MARK: - Devolver duas vezes

/// O mesmo programa com um dono e, só no desenho, com dois. O teste confere no rustc a parte que existe: o
/// bloco devolvido no `}` é o que o texto seguinte recebe.
nonisolated enum DoubleFreeSteps {
    /// Os lugares do heap.
    enum Block: String { case a = "A", b = "B" }

    struct Step {
        let line: Int
        /// Quem aponta para cada bloco, na ordem em que nasceu.
        var owners: [(name: String, block: Block)] = []
        var moved: [String] = []
        /// O que cada bloco guarda; vazio é um bloco devolvido.
        var content: [Block: String] = [:]
        /// A lista de onde o alocador tira o próximo bloco pequeno.
        var free: [Block] = []
        var wrong = false
        let note: String
    }

    static func program(_ lang: AppLanguage) -> String {
        """
        fn main() {
            {
                let s1 = String::from("\(lang.t("hi!", "oi!"))");
                let s2 = s1;
            }
            let \(lang.t("name", "nome")) = String::from("ana");
            let \(lang.t("password", "senha")) = String::from("123");
        }
        """
    }

    static func steps(twoOwners: Bool, _ lang: AppLanguage) -> [Step] {
        let text = lang.t("hi!", "oi!"), name = lang.t("name", "nome"), password = lang.t("password", "senha")
        let first = Step(line: 3, owners: [("s1", .a)], content: [.a: text],
                         note: lang.t("The allocator hands over block A, and `s1` is its owner.", "O alocador entrega o bloco A, e `s1` é o dono dele."))
        guard twoOwners else {
            return [
                first,
                Step(line: 4, owners: [("s2", .a)], moved: ["s1"], content: [.a: text], note: lang.t("The move: one block, one owner.", "O move: um bloco, um dono.")),
                Step(line: 5, content: [.a: ""], free: [.a],
                     note: lang.t("At the `}`, one `drop`. Block A goes to the list of free blocks, once.", "No `}`, um `drop`. O bloco A vai para a lista de blocos livres, uma vez.")),
                Step(line: 6, owners: [(name, .a)], content: [.a: "ana"], note: lang.t("The next text gets block A back out of the list.", "O texto seguinte recebe o bloco A, tirado da lista.")),
                Step(line: 7, owners: [(name, .a), (password, .b)], content: [.a: "ana", .b: "123"],
                     note: lang.t("The list is empty, so this one gets another block. Each text has its own.", "A lista está vazia, e este recebe outro bloco. Cada texto tem o seu.")),
            ]
        }
        return [
            first,
            Step(line: 4, owners: [("s1", .a), ("s2", .a)], content: [.a: text],
                 note: lang.t("Suppose the assignment left both valid: one block, two owners.", "Suponha que a atribuição deixasse os dois valendo: um bloco, dois donos.")),
            Step(line: 5, owners: [("s1", .a)], content: [.a: ""], free: [.a],
                 note: lang.t("At the `}`, `s2` is dropped and gives block A back. `s1` still points to it.", "No `}`, `s2` é descartado e devolve o bloco A. `s1` ainda aponta para ele.")),
            Step(line: 5, content: [.a: ""], free: [.a, .a], wrong: true,
                 note: lang.t("Now `s1` is dropped, and gives A back again. The list has the same block twice.", "Agora `s1` é descartado, e devolve o A de novo. A lista tem o mesmo bloco duas vezes.")),
            Step(line: 6, owners: [(name, .a)], content: [.a: "ana"], free: [.a], wrong: true,
                 note: lang.t("`name` gets block A, and A is still on the list, as if nobody were using it.", "`nome` recebe o bloco A, e o A continua na lista, como se ninguém o usasse.")),
            Step(line: 7, owners: [(name, .a), (password, .a)], content: [.a: "123"], wrong: true,
                 note: lang.t("`password` gets A too, and writes over it. `name` now reads `123`. An error made at line 5 shows up at line 7, somewhere unrelated.",
                              "`senha` também recebe o A, e escreve por cima. `nome` agora diz `123`. Um erro da linha 5 aparece na 7, num lugar que não tem nada com ele.")),
        ]
    }
}

private struct DoubleFreeFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var twoOwners = false

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Rule", "Regra"), selection: $twoOwners, options: [
                (false, lang.t("with the move", "com o move")), (true, lang.t("if both were owners", "se os dois fossem donos")),
            ])
            SameHeight(twoOwners, among: [false, true]) { twoOwners in
                let steps = DoubleFreeSteps.steps(twoOwners: twoOwners, lang)
                VStack(spacing: 14) {
                    verdict(twoOwners)
                    FigureSteps(notes: steps.map(\.note)) { step in
                        CodeStage(DoubleFreeSteps.program(lang), line: steps[step].line, fails: steps[step].wrong) { board(steps[step]) }
                    }
                }
            }
        }
    }

    private func verdict(_ twoOwners: Bool) -> some View {
        Label(twoOwners ? lang.t("Rust never runs this: using s1 after line 4 does not compile.", "O Rust nunca roda isto: usar s1 depois da linha 4 não compila.")
                  : lang.t("This is what Rust does.", "É o que o Rust faz."),
              systemImage: twoOwners ? "nosign" : "checkmark.circle")
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4))
            .foregroundStyle(twoOwners ? Theme.fail : Theme.pass)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func board(_ step: DoubleFreeSteps.Step) -> some View {
        let s = scale.figureScale
        let names = ["s1", "s2", lang.t("name", "nome"), lang.t("password", "senha")]
        let row = 34 * s, nameWidth = 84 * s, blockX = 164 * s
        func nameY(_ name: String) -> CGFloat { CGFloat(names.firstIndex(of: name) ?? 0) * row + 24 * s }
        func blockY(_ block: DoubleFreeSteps.Block) -> CGFloat { (block == .a ? 38 : 106) * s }
        let shelf = 182 * s
        return PinBoard(284 * s, 226 * s) {
            LabelText(lang.t("Owners", "Donos")).pin(0, 0)
            LabelText("Heap").pin(blockX, 0)
            ForEach(names, id: \.self) { name in
                let owner = step.owners.first { $0.name == name }
                let moved = step.moved.contains(name)
                CodeLabel(name, color: moved ? Theme.secondary : Theme.text, strong: owner != nil)
                    .strikethrough(moved)
                    .frame(width: nameWidth, height: 26 * s)
                    .inkBox(owner == nil ? Theme.tertiary : RustInk.data, lit: owner != nil)
                    .opacity(owner != nil || moved ? 1 : 0)
                    .pin(0, nameY(name))
            }
            ForEach(step.owners, id: \.name) { owner in
                let dangling = step.content[owner.block]?.isEmpty ?? true
                PointerArrow(from: CGPoint(x: nameWidth + 4 * s, y: nameY(owner.name) + 13 * s), to: CGPoint(x: blockX - 5 * s, y: blockY(owner.block) + 15 * s), bend: 26 * s)
                    .stroke(dangling || (step.wrong && step.owners.count > 1) ? Theme.fail : Theme.link,
                            style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round, dash: dangling ? [4, 3] : []))
                    .pin(CGRect(x: 0, y: 0, width: 284 * s, height: 226 * s))
            }
            ForEach([DoubleFreeSteps.Block.a, .b], id: \.self) { block in
                self.block(block, content: step.content[block]).opacity(step.content[block] == nil ? 0 : 1).pin(blockX, blockY(block))
            }
            SmallLabel(lang.t("the allocator's free blocks", "blocos livres do alocador")).pin(0, shelf - 6 * s, .bottomLeading)
            Color.clear.inkBox(step.free.count > 1 ? Theme.fail : Theme.tertiary, lit: false, dashed: true).pin(CGRect(x: 0, y: shelf, width: 284 * s, height: 40 * s))
            if step.free.isEmpty { SmallLabel(lang.t("none", "nenhum"), color: Theme.tertiary).pin(12 * s, shelf + 20 * s, .leading) }
            ForEach(Array(step.free.enumerated()), id: \.offset) { index, block in
                tag(block, tint: step.free.count > 1 ? Theme.fail : Theme.pass)
                    .transition(.offset(y: -60 * s).combined(with: .opacity))
                    .pin((12 + CGFloat(index) * 40) * s, shelf + 20 * s, .leading)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken(step))
    }

    private func tag(_ block: DoubleFreeSteps.Block, tint: Color) -> some View {
        CodeLabel(block.rawValue, size: 13, strong: true).frame(width: 30 * scale.figureScale, height: 26 * scale.figureScale).inkBox(tint)
    }

    private func block(_ block: DoubleFreeSteps.Block, content: String?) -> some View {
        let s = scale.figureScale, empty = content?.isEmpty ?? true
        return HStack(spacing: 6) {
            HStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { index in
                    let cells = Array(content ?? "")
                    CodeLabel(cells.indices.contains(index) ? String(cells[index]) : " ", size: 13, strong: true)
                        .frame(width: 27 * s, height: 30 * s)
                        .overlay(alignment: .leading) { if index > 0 { Rectangle().fill(Theme.hairline).frame(width: 1) } }
                }
            }
            .background { if empty { Hatching().stroke(Theme.tertiary.opacity(0.5), lineWidth: 1) } }
            .inkBox(empty ? Theme.tertiary : RustInk.text, lit: !empty, dashed: empty)
            CodeLabel(block.rawValue, color: Theme.secondary, size: 13, strong: true)
        }
    }

    private func spoken(_ step: DoubleFreeSteps.Step) -> String {
        let owners = step.owners.map { lang.t("\($0.name) owns block \($0.block.rawValue)", "\($0.name) é dono do bloco \($0.block.rawValue)") }
        let free = lang.t("Free blocks: ", "Blocos livres: ") + (step.free.isEmpty ? lang.t("none", "nenhum") : step.free.map(\.rawValue).joined(separator: ", "))
        return (owners + [free]).joined(separator: ". ")
    }
}
