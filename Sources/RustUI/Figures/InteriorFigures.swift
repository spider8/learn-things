import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// The borrowing rule with a counter in place of the proof.
enum InteriorFigures: String, FigureGroup {
    case flag = "refcell-flag"

    var body: some View {
        switch self {
        case .flag: BorrowFlagFigure()
        }
    }
}

/// A `RefCell<i32>` and its live guards: what each call answers and the line it becomes.
nonisolated struct BorrowFlag: Equatable, Sendable {
    enum Kind: Equatable, Sendable { case shared, exclusive }

    struct Guard: Identifiable, Equatable, Sendable {
        let id: Int
        let kind: Kind
        var name: String { (kind == .shared ? "r" : "w") + "\(id)" }
    }

    enum Outcome: Equatable, Sendable { case start, lent, released, refused(Kind) }

    /// `try_borrow` returns `Err`; `borrow` panics, and the program ends there.
    let tries: Bool
    private(set) var guards: [Guard] = []
    private(set) var lines = ["let c = RefCell::new(5);"]
    private(set) var last = Outcome.start
    private var made = 0

    static let capacity = 8
    static let bytes = 16

    init(tries: Bool) { self.tries = tries }

    /// Zero: free. Positive: how many are reading. -1: someone is writing.
    var count: Int { guards.contains { $0.kind == .exclusive } ? -1 : guards.count }
    var stopped: Bool { if case .refused = last { !tries } else { false } }
    var full: Bool { lines.count >= Self.capacity }

    /// The panic message, or the name of the `try_` error, for whoever asked for `kind` and didn't get it.
    static func message(_ kind: Kind) -> String { kind == .exclusive ? "RefCell already borrowed" : "RefCell already mutably borrowed" }
    static func error(_ kind: Kind) -> String { kind == .exclusive ? "BorrowMutError" : "BorrowError" }

    static func allows(_ kind: Kind, count: Int) -> Bool { kind == .shared ? count >= 0 : count == 0 }

    mutating func borrow(_ kind: Kind) {
        guard !stopped, !full else { return }
        made += 1
        let guardian = Guard(id: made, kind: kind)
        lines.append("let \(guardian.name) = c.\(tries ? "try_" : "")borrow\(kind == .exclusive ? "_mut" : "")();")
        if Self.allows(kind, count: count) {
            guards.append(guardian)
            last = .lent
        } else {
            last = .refused(kind)
        }
    }

    mutating func release(_ guardian: Guard) {
        guard !stopped, !full, let index = guards.firstIndex(of: guardian) else { return }
        guards.remove(at: index)
        lines.append("drop(\(guardian.name));")
        last = .released
    }
}

private struct BorrowFlagFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var cell = BorrowFlag(tries: false)

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Which method", "Qual método"), selection: Binding(get: { cell.tries }, set: { cell = BorrowFlag(tries: $0) }), options: [
                (false, "borrow · borrow_mut"), (true, "try_borrow · try_borrow_mut"),
            ])
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 30) { program; memory }
                VStack(spacing: 16) { memory; program }
            }
            HStack(spacing: 8) {
                action(cell.tries ? "try_borrow()" : "borrow()", RoleInk.shared) { cell.borrow(.shared) }
                action(cell.tries ? "try_borrow_mut()" : "borrow_mut()", RoleInk.exclusive) { cell.borrow(.exclusive) }
                Button { cell = BorrowFlag(tries: cell.tries) } label: { Image(systemName: "arrow.counterclockwise") }
                    .figureControls()
                    .disabled(cell.lines.count == 1)
                    .help(lang.t("Start over", "Recomeçar")).accessibilityLabel(lang.t("Start over", "Recomeçar"))
            }
            FigureNote(note, color: cell.stopped ? Theme.fail : Theme.secondary, reserving: allNotes, lines: .center).frame(maxWidth: 560)
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: cell)
    }

    private func action(_ name: String, _ tint: Color, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { Mono(name, color: cell.stopped || cell.full ? Theme.secondary : tint, weight: .semibold) }
            .disabled(cell.stopped || cell.full)
    }

    private var program: some View {
        let longest = cell.tries ? "let w1 = c.try_borrow_mut();" : "let w1 = c.borrow_mut();"
        return ZStack(alignment: .topLeading) {
            CodeLines(Array(repeating: longest, count: BorrowFlag.capacity).joined(separator: "\n"), line: nil).hidden().accessibilityHidden(true)
            CodeLines(cell.lines.joined(separator: "\n"), line: cell.lines.count, fails: isRefused)
        }
    }

    private var isRefused: Bool { if case .refused = cell.last { true } else { false } }

    private var memory: some View {
        let s = scale.figureScale
        return VStack(alignment: .leading, spacing: 34 * s) {
            NamedBox("c", detail: "RefCell<i32>, \(BorrowFlag.bytes) bytes") {
                HStack(alignment: .top, spacing: 4) {
                    cellPart(lang.t("borrows", "empréstimos"), "\(cell.count)", bytes: 8, tint: cell.count == 0 ? Theme.pass : cell.count > 0 ? RoleInk.shared : RoleInk.exclusive)
                    cellPart(lang.t("value", "valor"), "5", bytes: 4, tint: RoleInk.value).linkEnd("value")
                    cellPart(lang.t("padding", "folga"), "", bytes: 4, tint: nil)
                }
            }
            HStack(spacing: 8) {
                ForEach(cell.guards) { guardian in
                    let tint = guardian.kind == .shared ? RoleInk.shared : RoleInk.exclusive
                    Button { cell.release(guardian) } label: {
                        HStack(spacing: 5) {
                            Mono("\(guardian.name) \(guardian.kind == .shared ? "Ref" : "RefMut")", color: tint, weight: .semibold)
                            Image(systemName: "xmark").font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .bold)).foregroundStyle(Theme.secondary)
                        }
                        .padding(.horizontal, 7).padding(.vertical, 5)
                        .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: Theme.chipRadius))
                        .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius).strokeBorder(tint.opacity(0.6)))
                    }
                    .buttonStyle(.plain)
                    .disabled(cell.stopped || cell.full)
                    .help("drop(\(guardian.name))").accessibilityLabel("drop(\(guardian.name))")
                    .linkEnd(guardian.name)
                    .transition(.scale.combined(with: .opacity))
                }
                if cell.guards.isEmpty { Caption(lang.t("no live guard", "nenhuma guarda viva"), size: 12) }
            }
            .frame(minHeight: 28 * s)
        }
        .frame(minWidth: 300 * s, alignment: .leading)
        .links(cell.guards.map { FigureLink($0.name, to: "value", tint: $0.kind == .shared ? RoleInk.shared : RoleInk.exclusive, route: .up) })
    }

    /// A part of the `RefCell`, with its width proportional to the bytes.
    private func cellPart(_ name: String, _ value: String, bytes: Int, tint: Color?) -> some View {
        let s = scale.figureScale, shape = RoundedRectangle(cornerRadius: Theme.chipRadius)
        return VStack(spacing: 4) {
            Mono(value, size: 20, color: tint ?? Theme.text, weight: .bold)
                .contentTransition(.numericText())
                .frame(width: CGFloat(bytes) * 17 * s, height: 38 * s)
                .background((tint ?? .clear).opacity(0.14), in: shape)
                .overlay(shape.strokeBorder((tint ?? Theme.tertiary).opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: tint == nil ? [4, 3] : [])))
            Caption(name)
            Caption(lang.many(bytes, "byte", "bytes", "byte", "bytes"), size: 10, color: Theme.tertiary)
        }
        .accessibilityElement(children: .combine)
    }

    private var note: String { text(cell.last, tries: cell.tries, count: cell.count, full: cell.full) }

    private var allNotes: [String] {
        [text(.start, tries: false, count: 0, full: false), text(.lent, tries: false, count: 2, full: false), text(.released, tries: false, count: 1, full: false),
         text(.refused(.shared), tries: false, count: -1, full: false), text(.refused(.shared), tries: true, count: -1, full: false),
         text(.refused(.exclusive), tries: true, count: 2, full: false)]
    }

    private func text(_ outcome: BorrowFlag.Outcome, tries: Bool, count: Int, full: Bool) -> String {
        if case .refused(let kind) = outcome {
            let why = kind == .exclusive
                ? lang.t("To write, the counter has to be 0, and it is \(count).", "Para escrever, o contador precisa ser 0, e ele é \(count).")
                : lang.t("To read, the counter can't be -1.", "Para ler, o contador não pode ser -1.")
            return why + (tries
                ? lang.t(" The answer is `Err(\(BorrowFlag.error(kind)))`, nothing changes and the program goes on.", " A resposta é `Err(\(BorrowFlag.error(kind)))`, nada muda e o programa segue.")
                : lang.t(" Panic: *\(BorrowFlag.message(kind))*. The program stops here.", " Pânico: *\(BorrowFlag.message(kind))*. O programa para aqui."))
        }
        if full { return lang.t("That's enough lines. Start over to try another order.", "Já são linhas demais. Recomece para tentar outra ordem.") }
        switch outcome {
        case .lent where count == -1: return lang.t("The counter became -1: one writer, and nobody else.", "O contador virou -1: um escritor, e mais ninguém.")
        case .lent: return lang.t("One more reader: the counter went up to \(count). Try to write now.", "Mais um leitor: o contador subiu para \(count). Experimente escrever agora.")
        case .released: return count == 0
            ? lang.t("The last guard is gone, and the counter is back to 0.", "A última guarda se foi, e o contador voltou a 0.")
            : lang.t("One guard fewer: the counter went down to \(count).", "Uma guarda a menos: o contador desceu para \(count).")
        default: return lang.t("Nobody has borrowed anything yet. Ask for a few borrows, and click a guard to drop it.", "Ninguém pegou nada emprestado ainda. Peça alguns empréstimos, e clique numa guarda para descartá-la.")
        }
    }
}
