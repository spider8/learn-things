import Foundation
import LearnCore

/// The texts of the Chomsky hierarchy and each type's machine trying to recognize them, step by step.
public enum LanguageLadder {
    /// From type 3, the simplest, to 0.
    public enum Band: Int, CaseIterable, Sendable, Identifiable {
        case regular = 3, contextFree = 2, contextSensitive = 1, unrestricted = 0
        public var id: Int { rawValue }
    }

    public enum Sample: String, CaseIterable, Sendable, Identifiable {
        case runs, matched, nested, tripled, copied, halting
        public var id: String { rawValue }

        /// The simplest band that is enough.
        public var band: Band {
            switch self {
            case .runs: .regular
            case .matched, .nested: .contextFree
            case .tripled, .copied: .contextSensitive
            case .halting: .unrestricted
            }
        }

        public func text(_ n: Int) -> [Character] {
            func times(_ char: Character) -> [Character] { Array(repeating: char, count: n) }
            return switch self {
            case .runs: times("a") + ["b", "b"]
            case .matched: times("a") + times("b")
            case .nested: times("(") + times(")") + ["(", ")"]
            case .tripled: times("a") + times("b") + times("c")
            case .copied: Array("abcdef".prefix(n)) + Array("abcdef".prefix(n))
            case .halting: Array("n≠1: n-=2")
            }
        }

        /// The state where the finite automaton accepts: that of the last phase, or that of the
        /// count back at zero. No state recognizes the other languages.
        public var accepting: Int? {
            switch self {
            case .runs: 2
            case .matched, .nested: 0
            case .tripled, .copied, .halting: nil
            }
        }
    }

    /// How far the finite automaton counts: one state per number, plus zero.
    public static let counters = 3

    public struct Step: Sendable, Hashable {
        /// How many characters have been read; on a tape, where the head is.
        public var head: Int
        /// The finite automaton's highlighted counter (0 to `counters`), or the stack's phase.
        public var state = 0
        public var stack: [Character] = []
        /// The tape cells already crossed off.
        public var crossed: Set<Int> = []
        public var message: Localized
        public var ending: Ending?
    }

    public enum Ending: Sendable { case accepted, lost, endless }

    public struct Localized: Sendable, Hashable {
        public let en: String
        public let pt: String
        public init(_ en: String, _ pt: String) { self.en = en; self.pt = pt }
        public func callAsFunction(_ language: AppLanguage) -> String { language.t(en, pt) }
    }

    /// The band's machine reading the text. In a band above the needed one, the machine that is
    /// enough runs: the one above contains the one below and just leaves the extra resource idle.
    public static func run(_ sample: Sample, in band: Band, n: Int) -> [Step] {
        let text = sample.text(n)
        if band.rawValue < sample.band.rawValue { return run(sample, in: sample.band, n: n) }
        switch (band, sample) {
        case (.regular, .runs): return runs(text)
        case (.regular, .halting), (.contextFree, .halting), (.contextSensitive, .halting): return cannotRun(text, band)
        case (.regular, _): return counting(sample, text)
        case (.contextFree, .tripled): return stackSpent(text)
        case (.contextFree, .copied): return stackReversed(text)
        case (.contextFree, _): return stack(text)
        case (.contextSensitive, .tripled): return crossingTriples(text)
        case (.contextSensitive, _): return crossingCopies(text)
        case (.unrestricted, _): return halting(n)
        }
    }

    // MARK: Finite automaton

    private static func runs(_ text: [Character]) -> [Step] {
        var steps = [Step(head: 0, message: Localized("The machine leaves state 0, and each phase has its own: 1 for the <code>a</code>s, 2 for the <code>b</code>s.", "A máquina sai do estado 0, e cada fase tem o seu: 1 para os <code>a</code>, 2 para os <code>b</code>."))]
        for (i, char) in text.enumerated() {
            let state = char == "a" ? 1 : 2
            steps.append(Step(head: i + 1, state: state, message: char == "a"
                ? Localized("An <code>a</code>: stays in the first phase. How many there were makes no difference.", "Um <code>a</code>: continua na primeira fase. Quantos vieram não faz diferença.")
                : Localized("A <code>b</code>: second phase. From here an <code>a</code> would be an error.", "Um <code>b</code>: segunda fase. Daqui em diante, um <code>a</code> seria erro.")))
        }
        steps[steps.count - 1].ending = .accepted
        steps[steps.count - 1].message = Localized("The text ends on a double ring: accepted. Three states are enough for any length, and nothing had to be counted.", "O texto acaba num aro duplo: aceito. Três estados bastam para qualquer tamanho, e não foi preciso contar nada.")
        return steps
    }

    private static func counting(_ sample: Sample, _ text: [Character]) -> [Step] {
        let open: Character = sample == .nested ? "(" : "a"
        var steps = [Step(head: 0, message: Localized("The only memory is which state is lit. With \(counters + 1) states, it can tell 0, 1, 2 and \(counters) apart.", "A única memória é qual estado está aceso. Com \(counters + 1) estados, distingue 0, 1, 2 e \(counters)."))]
        var count = 0
        for (i, char) in text.enumerated() {
            let reading = sample == .copied ? i < text.count / 2 : char == open
            if reading {
                guard count < counters else {
                    steps.append(Step(head: i + 1, state: count, message: lost(sample, seen: i + 1), ending: .lost))
                    return steps
                }
                count += 1
                steps.append(Step(head: i + 1, state: count, message: Localized("<code>\(char)</code> number \(count): one more state lit.", "<code>\(char)</code> número \(count): acende mais um estado.")))
            } else if sample == .copied {
                steps.append(Step(head: i, state: count, message: Localized(
                    "The copy starts, and the lit state only says <em>how many</em> letters there were, not <em>which</em>. A state per possible word would be needed, and there is no end to them.",
                    "Começa a cópia, e o estado aceso só diz <em>quantas</em> letras vieram, não <em>quais</em>. Seria preciso um estado para cada palavra possível, e elas não acabam."), ending: .lost))
                return steps
            } else if char == "c" {
                break
            } else {
                count -= 1
                steps.append(Step(head: i + 1, state: count, message: Localized("<code>\(char)</code>: goes back one state.", "<code>\(char)</code>: volta um estado.")))
            }
        }
        if sample == .tripled {
            steps.append(Step(head: text.count / 3 * 2, state: 0, message: Localized(
                "The <code>b</code>s matched, but undoing the count erased it: nothing is left to compare with the <code>c</code>s.",
                "Os <code>b</code> bateram, mas desfazer a conta a apagou: não sobra nada para comparar com os <code>c</code>."), ending: .lost))
            return steps
        }
        steps[steps.count - 1].ending = .accepted
        steps[steps.count - 1].message = Localized(
            "It worked, but only because the count doesn’t go past \(counters). With n = 4 it would run out of states: any fixed number of states has a text that overflows it.",
            "Deu certo, mas só porque a conta não passa de \(counters). Com n = 4 faltaria estado: todo número fixo de estados tem um texto que o estoura.")
        return steps
    }

    private static func lost(_ sample: Sample, seen: Int) -> Localized {
        Localized(
            "Symbol number \(seen) and no state left: it stays on \(counters). From here on, the machine can’t tell \(counters) from \(seen), so it accepts texts it should reject.",
            "Símbolo número \(seen) e nenhum estado sobrando: fica no \(counters). Daqui em diante a máquina não distingue \(counters) de \(seen), e aceita textos que devia recusar.")
    }

    // MARK: Pushdown automaton

    private static func stack(_ text: [Character]) -> [Step] {
        var steps = [Step(head: 0, message: Localized("A finite automaton plus a stack, which grows as needed.", "Um autômato finito mais uma pilha, que cresce quanto precisar."))]
        var pile: [Character] = []
        for (i, char) in text.enumerated() {
            if char == "a" || char == "(" {
                pile.append(char)
                steps.append(Step(head: i + 1, state: 0, stack: pile, message: Localized("<code>\(char)</code> opens: push it. The stack holds \(pile.count).", "<code>\(char)</code> abre: empilha. A pilha tem \(pile.count).")))
            } else {
                pile.removeLast()
                steps.append(Step(head: i + 1, state: 1, stack: pile, message: Localized("<code>\(char)</code> closes: pop its partner. \(pile.count) left.", "<code>\(char)</code> fecha: desempilha o par dele. \(pile.count == 1 ? "Falta 1" : "Faltam \(pile.count)").")))
            }
        }
        steps[steps.count - 1].ending = .accepted
        steps[steps.count - 1].message = Localized("The input and the stack ended together: accepted, for any n. The stack held the count that no fixed set of states can.", "A entrada e a pilha acabaram juntas: aceito, para qualquer n. A pilha guardou a conta que nenhum número fixo de estados guarda.")
        return steps
    }

    private static func stackSpent(_ text: [Character]) -> [Step] {
        let third = text.count / 3
        var steps = Array(stack(Array(text.prefix(2 * third))).dropLast())
        steps.append(Step(head: 2 * third, state: 1, message: Localized("The last <code>b</code> took the last <code>a</code>: the stack is empty.", "O último <code>b</code> tirou o último <code>a</code>: a pilha está vazia.")))
        steps.append(Step(head: 2 * third, state: 1, message: Localized(
            "Here comes the first <code>c</code>, and the stack is empty: the count was spent comparing with the <code>b</code>s. A second count needs a second memory.",
            "Chega o primeiro <code>c</code> e a pilha está vazia: a conta foi gasta comparando com os <code>b</code>. Uma segunda comparação pede outra memória."), ending: .lost))
        return steps
    }

    private static func stackReversed(_ text: [Character]) -> [Step] {
        let half = text.count / 2
        var steps = [Step(head: 0, message: Localized("Push the first word, to compare it with the copy.", "Empilha a primeira palavra, para comparar com a cópia."))]
        for i in 0..<half {
            steps.append(Step(head: i + 1, stack: Array(text.prefix(i + 1)), message: Localized("Push <code>\(text[i])</code>.", "Empilha <code>\(text[i])</code>.")))
        }
        guard half > 1 else {
            steps.append(Step(head: 2, state: 1, message: Localized("With one letter it works: there is no order to get wrong. Raise n.", "Com uma letra só dá certo: não há ordem para errar. Suba n."), ending: .accepted))
            return steps
        }
        steps.append(Step(head: half, state: 1, stack: Array(text.prefix(half)), message: Localized(
            "The copy starts with <code>\(text[half])</code>, which is at the <em>bottom</em>; the top holds <code>\(text[half - 1])</code>. A stack gives things back in reverse, and a copy asks for the same order.",
            "A cópia começa por <code>\(text[half])</code>, que está no <em>fundo</em>; no topo está <code>\(text[half - 1])</code>. A pilha devolve ao contrário, e a cópia pede a mesma ordem."), ending: .lost))
        return steps
    }

    // MARK: Tape the size of the input

    private static func crossingTriples(_ text: [Character]) -> [Step] {
        let n = text.count / 3
        var steps = [Step(head: 0, message: Localized("The tape is the input itself: the head goes both ways and can write over it.", "A fita é a própria entrada: a cabeça vai e volta e pode escrever por cima."))]
        var crossed: Set<Int> = []
        for i in 0..<n {
            for (at, name) in [(i, "a"), (n + i, "b"), (2 * n + i, "c")] {
                crossed.insert(at)
                steps.append(Step(head: at, crossed: crossed, message: Localized("Round \(i + 1): cross out one <code>\(name)</code>.", "Volta \(i + 1): risca um <code>\(name)</code>.")))
            }
        }
        steps.append(Step(head: text.count, crossed: crossed, message: Localized("Everything crossed out, nothing left over: accepted. The memory used was the space of the input.", "Tudo riscado e nada sobrando: aceito. A memória usada foi o espaço da própria entrada."), ending: .accepted))
        return steps
    }

    private static func crossingCopies(_ text: [Character]) -> [Step] {
        let half = text.count / 2
        var steps = [Step(head: 0, message: Localized("The head can go back: compare each letter with the one in the same place in the copy.", "A cabeça pode voltar: compara cada letra com a do mesmo lugar na cópia."))]
        var crossed: Set<Int> = []
        for i in 0..<half {
            for at in [i, half + i] {
                crossed.insert(at)
                steps.append(Step(head: at, crossed: crossed, message: at < half
                    ? Localized("Cross out <code>\(text[i])</code> and go look for its copy.", "Risca <code>\(text[i])</code> e vai procurar a cópia dele.")
                    : Localized("The copy is also <code>\(text[at])</code>: cross it out and go back.", "A cópia também é <code>\(text[at])</code>: risca e volta.")))
            }
        }
        steps.append(Step(head: text.count, crossed: crossed, message: Localized("All pairs matched: accepted. This is “declared before use”: the use has to copy a name that is far behind.", "Todos os pares bateram: aceito. É o “declarado antes do uso”: o uso precisa repetir um nome que ficou lá atrás."), ending: .accepted))
        return steps
    }

    // MARK: Turing machine

    private static func cannotRun(_ text: [Character], _ band: Band) -> [Step] {
        let why = switch band {
        case .regular: Localized("It can check that the program is well typed character by character, and no more: running it takes memory for the variables.", "Ele confere a escrita do programa, letra por letra, e só: para executá-lo falta memória para as variáveis.")
        case .contextFree: Localized("The stack checks the nesting of the program, but its variables change in any order, and a stack only shows the top.", "A pilha confere o aninhamento do programa, mas as variáveis dele mudam em qualquer ordem, e a pilha só mostra o topo.")
        default: Localized("The tape ends where the program text ends, and a program can use far more memory than its own size.", "A fita acaba onde acaba o texto do programa, e um programa pode usar muito mais memória do que o tamanho dele.")
        }
        return [
            Step(head: 0, message: Localized("The question isn’t about how the text is written, but about what happens when it runs.", "A pergunta não é sobre como o texto está escrito, e sim sobre o que acontece quando ele roda.")),
            Step(head: text.count, message: why, ending: .lost),
        ]
    }

    /// `enquanto n ≠ 1: n = n − 2`: with odd n it reaches 1 and stops; with even n it goes past it
    /// and never comes back.
    private static func halting(_ n: Int) -> [Step] {
        var steps = [Step(head: 0, state: n, message: Localized("The tape has no end, so it can simulate the program step by step, starting at n = \(n).", "A fita não tem fim, então dá para simular o programa passo a passo, começando com n = \(n)."))]
        func tick(_ count: Int) {
            let value = n - 2 * count
            steps.append(Step(head: count, state: value, message: Localized("After \(count) \(count == 1 ? "round" : "rounds"): n = \(value).", "Depois de \(count) \(count == 1 ? "volta" : "voltas"): n = \(value).")))
        }
        guard n % 2 == 1 else {
            for count in [1, 2, 3, 1000] { tick(count) }
            steps.append(Step(head: 1000, state: n - 2000, message: Localized("Still running. The simulator only knows that it hasn’t stopped <em>yet</em>: when the program never stops, this machine never answers.", "Continua rodando. O simulador só sabe que <em>ainda</em> não parou: quando o programa não para, esta máquina nunca responde."), ending: .endless))
            return steps
        }
        for count in 1..<max((n + 1) / 2, 1) { tick(count) }
        steps.append(Step(head: n / 2, state: 1, message: Localized("The program stopped, so the answer is yes. Now try an even n.", "O programa parou, então a resposta é sim. Agora experimente um n par."), ending: .accepted))
        return steps
    }
}
