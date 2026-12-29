import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// As figuras de "Traits na prática".
enum TraitsInPracticeFigures: String, FigureGroup {
    case orphan = "orphan-rule"
    case operators = "operator-to-method"

    var body: some View {
        switch self {
        case .orphan: OrphanFigure()
        case .operators: OperatorFigure()
        }
    }
}

// MARK: - De quem é a implementação

/// Quem pode escrever um `impl Trait for Tipo`: o dono da trait ou o dono do tipo.
nonisolated struct TraitOwner: Hashable, CaseIterable {
    let ownTrait: Bool
    let ownType: Bool

    static let allCases = [(true, true), (true, false), (false, true), (false, false)].map { TraitOwner(ownTrait: $0, ownType: $1) }

    var allowed: Bool { ownTrait || ownType }

    func line(_ lang: AppLanguage) -> String {
        "impl \(ownTrait ? lang.t("Summary", "Resumo") : "Display") for \(ownType ? lang.t("Order", "Pedido") : "Vec<i32>")"
    }

    static let error = "error[E0117]: only traits defined in the current crate can be implemented for types defined outside of the crate"
}

private struct OrphanFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var picked = TraitOwner(ownTrait: false, ownType: false)

    var body: some View {
        VStack(spacing: 14) {
            Grid(horizontalSpacing: 10, verticalSpacing: 10) {
                GridRow {
                    Color.clear.frame(width: 1, height: 1)
                    head(lang.t("your type", "tipo seu"), lang.t("Order", "Pedido"))
                    head(lang.t("someone else's type", "tipo de fora"), "Vec<i32>")
                }
                GridRow {
                    head(lang.t("your trait", "trait sua"), lang.t("Summary", "Resumo"))
                    cell(TraitOwner(ownTrait: true, ownType: true))
                    cell(TraitOwner(ownTrait: true, ownType: false))
                }
                GridRow {
                    head(lang.t("outside trait", "trait de fora"), "Display")
                    cell(TraitOwner(ownTrait: false, ownType: true))
                    cell(TraitOwner(ownTrait: false, ownType: false))
                }
            }
            CodeLabel(picked.line(lang), size: 13.5, strong: true).contentTransition(.opacity)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { writers }
                VStack(spacing: 6) { writers }
            }
            RustcSays(answer(picked), reserving: [answer(TraitOwner(ownTrait: false, ownType: false))])
            FigureNote(note(picked), reserving: TraitOwner.allCases.map(note), lines: .center).frame(maxWidth: 560)
        }
        .moves(picked, .smooth(duration: 0.25))
    }

    private func head(_ role: String, _ name: String) -> some View {
        VStack(spacing: 2) {
            SmallLabel(role)
            CodeLabel(name, size: 12, strong: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func cell(_ owner: TraitOwner) -> some View {
        let tint = owner.allowed ? Theme.pass : Theme.fail
        return Button { picked = owner } label: {
            Image(systemName: owner.allowed ? "checkmark" : "xmark")
                .font(Theme.scaled(17, scale: scale, maxFactor: 1.4, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 118 * scale.figureScale, height: 52 * scale.figureScale)
                .inkBox(tint, lit: owner == picked)
                .overlay { if owner == picked { RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous).strokeBorder(tint, lineWidth: 2) } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(owner.line(lang))
        .accessibilityValue(owner.allowed ? lang.t("compiles", "compila") : "E0117")
        .accessibilityAddTraits(owner == picked ? .isSelected : [])
    }

    @ViewBuilder private var writers: some View {
        writer(lang.t("your crate", "seu crate"), can: true)
        writer(lang.t("any other crate", "qualquer outro crate"), can: !picked.allowed)
    }

    private func writer(_ name: String, can: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: can ? "pencil" : "pencil.slash")
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold))
                .foregroundStyle(can ? RustInk.data : Theme.tertiary)
                .accessibilityHidden(true)
            SmallLabel(can ? lang.t("\(name) could write it", "\(name) poderia escrever") : lang.t("\(name) could not", "\(name) não poderia"), color: can ? Theme.text : Theme.secondary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .inkBox(can ? RustInk.data : Theme.tertiary, lit: can)
    }

    private func answer(_ owner: TraitOwner) -> RustcSays.Outcome {
        owner.allowed ? .compiles(lang.t("It compiles.", "Compila.")) : .fails(TraitOwner.error)
    }

    private func note(_ owner: TraitOwner) -> String {
        switch (owner.ownTrait, owner.ownType) {
        case (true, true): lang.t("Both are yours, and nobody else knows either of them.", "Os dois são seus, e ninguém mais conhece nenhum deles.")
        case (true, false): lang.t("`Vec` is not yours, but the trait is: only you can say how it applies to a `Vec`.", "O `Vec` não é seu, mas a trait é: só você pode dizer como ela vale para um `Vec`.")
        case (false, true): lang.t("`Display` is not yours, but the type is: whoever wrote `Display` had never heard of it.", "O `Display` não é seu, mas o tipo é: quem escreveu o `Display` nunca ouviu falar dele.")
        case (false, false): lang.t("If this were allowed, two crates could write it in different ways, and a program using both would not know which one to choose.",
                                    "Se valesse, dois crates poderiam escrevê-la de jeitos diferentes, e um programa que usasse os dois não saberia qual escolher.")
        }
    }
}

// MARK: - O operador é um método

/// O que cada operador chama, como o recebe e o que o rustc diz de um tipo que não o tem.
nonisolated struct OperatorCall: Identifiable {
    /// Um pedaço da expressão. Os que têm o mesmo `id` nas duas linhas são a mesma coisa.
    struct Piece: Identifiable {
        let id: String
        let text: String
        var role = Role.plain
    }

    enum Role { case left, right, symbol, borrow, plain }

    let id: String
    let written: [Piece]
    let called: [Piece]
    let error: String

    static func all(_ lang: AppLanguage) -> [OperatorCall] {
        let point = lang.t("Point", "Ponto")
        func piece(_ id: String, _ text: String, _ role: Role = .plain) -> Piece { Piece(id: id, text: text, role: role) }
        let a = piece("a", "a", .left), b = piece("b", "b", .right), open = piece("open", "("), comma = piece("comma", ", "), close = piece("close", ")")
        return [
            OperatorCall(id: "a + b", written: [a, piece("op", " + ", .symbol), b], called: [piece("op", "Add::add", .symbol), open, a, comma, b, close],
                         error: "error[E0369]: cannot add `\(point)` to `\(point)`"),
            OperatorCall(id: "a == b", written: [a, piece("op", " == ", .symbol), b],
                         called: [piece("op", "PartialEq::eq", .symbol), open, piece("ra", "&", .borrow), a, comma, piece("rb", "&", .borrow), b, close],
                         error: "error[E0369]: binary operation `==` cannot be applied to type `\(point)`"),
            OperatorCall(id: "a += b", written: [a, piece("op", " += ", .symbol), b],
                         called: [piece("op", "AddAssign::add_assign", .symbol), open, piece("ra", "&mut ", .borrow), a, comma, b, close],
                         error: "error[E0368]: binary assignment operation `+=` cannot be applied to type `\(point)`"),
            OperatorCall(id: "a[i]", written: [a, piece("op", "[", .symbol), piece("b", "i", .right), piece("end", "]", .symbol)],
                         called: [piece("star", "*"), piece("op", "Index::index", .symbol), open, piece("ra", "&", .borrow), a, comma, piece("b", "i", .right), close],
                         error: "error[E0608]: cannot index into a value of type `\(point)`"),
            OperatorCall(id: "*a", written: [piece("op", "*", .symbol), a],
                         called: [piece("star", "*"), piece("op", "Deref::deref", .symbol), open, piece("ra", "&", .borrow), a, close],
                         error: "error[E0614]: type `\(point)` cannot be dereferenced"),
        ]
    }

    var call: String { called.map(\.text).joined() }
}

private struct OperatorFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var picked = 0
    @State private var hasImpl = true

    var body: some View {
        let all = OperatorCall.all(lang), current = all[picked]
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Operator", "Operador"), selection: $picked, options: all.indices.map { ($0, all[$0].id) })
            FigureSwitch(lang.t("the type implements the trait", "o tipo implementa a trait"), isOn: $hasImpl)
            WithWidth { board(current, min($0, 520 * scale.figureScale)) }
                .id(picked)
                .moves(hasImpl, .smooth(duration: 0.3))
            FlowLayout(spacing: 12) {
                ColorKey(lang.t("operator and method", "operador e método"), RustInk.tag)
                ColorKey(lang.t("the left side", "o da esquerda"), RustInk.data)
                ColorKey(lang.t("the right side", "o da direita"), RustInk.second)
                ColorKey(lang.t("only a loan", "só empréstimo"), RustInk.number)
            }
            RustcSays(answer(current), reserving: all.map { .fails($0.error) })
            FigureNote(notes[picked], reserving: notes, lines: .center).frame(maxWidth: 560)
        }
    }

    private func board(_ operation: OperatorCall, _ width: CGFloat) -> some View {
        let s = scale.figureScale
        // Cada letra de um texto de largura fixa ocupa 0,602 do corpo.
        let size = min(20, width / s / (CGFloat(operation.call.count) * 0.602 + 1)), letter = size * 0.602 * s
        func places(_ pieces: [OperatorCall.Piece]) -> [(piece: OperatorCall.Piece, x: CGFloat)] {
            var x = (width - CGFloat(pieces.reduce(0) { $0 + $1.text.count }) * letter) / 2
            return pieces.map { piece in
                defer { x += CGFloat(piece.text.count) * letter }
                return (piece, x + CGFloat(piece.text.count) * letter / 2)
            }
        }
        let above = places(operation.written), below = places(operation.called)
        let top = 34 * s, bottom = 118 * s
        return PinBoard(width, 138 * s) {
            SmallLabel(lang.t("what you write", "o que você escreve")).pin(width / 2, 0, .top)
            ForEach(above, id: \.piece.id) { piece, x in
                if let end = below.first(where: { $0.piece.id == piece.id }) {
                    PointerArrow(from: CGPoint(x: x, y: top + 15 * s), to: CGPoint(x: end.x, y: bottom - 16 * s))
                        .stroke(tint(piece.role).opacity(hasImpl ? 0.7 : 0.15), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                        .pin(CGRect(x: 0, y: 0, width: width, height: 138 * s))
                }
                CodeLabel(piece.text, color: tint(piece.role), size: size, strong: true).pin(x, top, .center)
            }
            ForEach(below, id: \.piece.id) { piece, x in
                CodeLabel(piece.text, color: tint(piece.role), size: size, strong: true).opacity(hasImpl ? 1 : 0.18).pin(x, bottom, .center)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("\(operation.id) becomes \(operation.call)", "\(operation.id) vira \(operation.call)"))
    }

    private func tint(_ role: OperatorCall.Role) -> Color {
        switch role {
        case .left: RustInk.data
        case .right: RustInk.second
        case .symbol: RustInk.tag
        case .borrow: RustInk.number
        case .plain: Theme.secondary
        }
    }

    private func answer(_ operation: OperatorCall) -> RustcSays.Outcome {
        hasImpl ? .compiles(lang.t("The two lines are the same program.", "As duas linhas são o mesmo programa.")) : .fails(operation.error)
    }

    private var notes: [String] {
        [
            lang.t("Both sides are handed over: with a type that is not `Copy`, `a` and `b` are moved.", "Os dois lados são entregues: num tipo que não é `Copy`, `a` e `b` são movidos."),
            lang.t("Comparing only looks. That is why two `String`s are still yours after `==`.", "Comparar só olha. É por isso que dois `String` continuam seus depois do `==`."),
            lang.t("The left side is borrowed with `&mut`, because it is changed in place. `a` has to be `mut`.", "O da esquerda é emprestado com `&mut`, porque muda no lugar. O `a` precisa ser `mut`."),
            lang.t("`index` returns a reference, and the compiler puts the `*` in front. What `i` may be is up to the type: a `HashMap` takes a key.", "`index` devolve uma referência, e o compilador põe o `*` na frente. O que o `i` pode ser depende do tipo: um `HashMap` recebe uma chave."),
            lang.t("`deref` says where the value is. This is what lets a `Box` be used as if it were what it holds.", "`deref` diz onde o valor está. É o que deixa um `Box` ser usado como se fosse o que ele guarda."),
        ]
    }
}
