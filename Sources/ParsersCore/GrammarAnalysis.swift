import Foundation
import LearnCore

/// O que dá para saber de uma gramática EBNF sem gerar o parser.
public struct GrammarAnalysis: Sendable {
    public let rules: [GrammarRule]
    /// Regras que podem começar por si mesmas, direta ou indiretamente.
    public let leftRecursive: [String]
    /// As chamadas que a descida faz sem ler nada, da primeira regra até uma se repetir:
    /// `[expr, expr]`, ou `[expr, termo, termo]`. Vazio quando ela não entra em laço logo no início.
    public let descentLoop: [String]
    /// Não terminais usados e nunca definidos.
    public let undefined: [String]
    /// Regras definidas e nunca alcançadas a partir da primeira.
    public let unreachable: [String]
    public let nullable: Set<String>
    /// Nomes com mais de uma regra.
    public let duplicated: [String]
    /// Regras com um `{ x }` em que `x` pode não ler nada: o laço da descida gira sem avançar.
    public let emptyLoops: [String]
    /// Regras ambíguas com certeza: a regra pode começar e pode terminar nela mesma, como em
    /// `expr = expr "+" expr | numero`, e a mesma entrada ganha duas árvores. Não acha toda
    /// ambiguidade, porque isso nenhum programa consegue.
    public let ambiguous: [String]
    /// Regras sem um caso que termine, como `a = "(" a ")"`: nenhum texto finito as satisfaz.
    public let endless: [String]
    /// Regras com uma faixa impossível: de trás para a frente, ou com um limite que não é um caractere.
    public let badRanges: [String]
    /// Regras com uma alternativa que outra da mesma escolha já cobre inteira: repetida, ou um
    /// caractere de uma faixa vizinha.
    public let coveredAlternatives: [String]

    /// As regras com recursão à esquerda escritas com repetição: `e = e "+" t | t` vira
    /// `e = t { "+" t }`. Só as que começam por si mesmas e deixam de ser recursivas com a troca.
    public let withRepetition: [GrammarRule]

    /// Quantos avisos a tela mostra: um por tipo de problema, com os nomes das regras juntos. Uma
    /// gramática sem regras conta como um.
    public var problemCount: Int {
        if rules.isEmpty { return 1 }
        return [leftRecursive, undefined, unreachable, duplicated, emptyLoops, ambiguous, endless, badRanges, coveredAlternatives].count { !$0.isEmpty }
    }

    public init(rules: [GrammarRule]) {
        self.rules = rules
        var names: [String] = [], duplicated: [String] = []
        for name in rules.map(\.name) {
            if !names.contains(name) { names.append(name) } else if !duplicated.contains(name) { duplicated.append(name) }
        }
        self.duplicated = duplicated
        let defined = Set(names)

        // Anuláveis por ponto fixo: uma regra é anulável se o lado direito pode não ler nada.
        var nullable = Set<String>()
        var changed = true
        while changed {
            changed = false
            for rule in rules where !nullable.contains(rule.name) && Self.leftmost(rule.expr, nullable).nullable {
                nullable.insert(rule.name)
                changed = true
            }
        }
        self.nullable = nullable

        // A → B quando B pode aparecer na ponta esquerda de A. Recursão à esquerda é A
        // alcançar a si mesma nesse grafo.
        var edges: [String: Set<String>] = [:]
        for rule in rules { edges[rule.name, default: []].formUnion(Self.leftmost(rule.expr, nullable).names) }
        func reaches(_ from: String, _ target: String) -> Bool {
            var seen = Set<String>(), queue = Array(edges[from] ?? [])
            while let n = queue.popLast() {
                if n == target { return true }
                if seen.insert(n).inserted { queue.append(contentsOf: edges[n] ?? []) }
            }
            return false
        }
        let leftRecursive = names.filter { reaches($0, $0) }
        self.leftRecursive = leftRecursive

        /// O caminho mais curto de `from` até uma de `targets`, com pelo menos uma chamada.
        func calls(from: String, to targets: [String]) -> [String]? {
            var paths = [[from]], seen = Set<String>()
            while !paths.isEmpty {
                let path = paths.removeFirst()
                for next in names where edges[path[path.count - 1]]?.contains(next) == true && seen.insert(next).inserted {
                    if targets.contains(next) { return path + [next] }
                    paths.append(path + [next])
                }
            }
            return nil
        }
        if let start = names.first,
           let entry = leftRecursive.contains(start) ? [start] : calls(from: start, to: leftRecursive),
           let rule = entry.last, let cycle = calls(from: rule, to: [rule]) {
            descentLoop = entry + cycle.dropFirst()
        } else {
            descentLoop = []
        }

        var used: [String] = []
        for rule in rules { for r in rule.expr.references where !used.contains(r) { used.append(r) } }
        undefined = used.filter { !defined.contains($0) }

        var reached = Set<String>(), queue = names.first.map { [$0] } ?? []
        let byName = Dictionary(rules.map { ($0.name, $0) }, uniquingKeysWith: { a, _ in a })
        while let n = queue.popLast() {
            guard reached.insert(n).inserted, let rule = byName[n] else { continue }
            queue.append(contentsOf: rule.expr.references)
        }
        unreachable = names.filter { !reached.contains($0) }

        let looping = Set(rules.filter { Self.repeatsNothing($0.expr, nullable) }.map(\.name))
        emptyLoops = names.filter(looping.contains)

        // Uma regra que não termina em nenhum texto não tem árvore nenhuma. Os nomes sem regra
        // contam como tokens.
        var productive = Set(used).subtracting(defined)
        changed = true
        while changed {
            changed = false
            for rule in rules where !productive.contains(rule.name) && Self.derivesText(rule.expr, productive) {
                productive.insert(rule.name)
                changed = true
            }
        }
        endless = names.filter { !productive.contains($0) }
        func named(where check: (GrammarExpr) -> Bool) -> [String] {
            let found = Set(rules.filter { Self.contains($0.expr, where: check) }.map(\.name))
            return names.filter(found.contains)
        }
        badRanges = named {
            guard case .range(let from, let to) = $0 else { return false }
            return from.count != 1 || to.count != 1 || !Self.inOrder(from, to)
        }
        coveredAlternatives = named {
            guard case .choice(let alts) = $0 else { return false }
            return alts.indices.contains { i in alts.indices.contains { $0 != i && Self.covers(alts[$0], alts[i]) } }
        }

        ambiguous = names.filter { name in
            let own = rules.filter { $0.name == name }.map(\.expr)
            return productive.contains(name) && own.contains { Self.edge($0, is: name, last: false) } && own.contains { Self.edge($0, is: name, last: true) }
        }

        let hopeless = duplicated + ambiguous
        withRepetition = rules.filter { leftRecursive.contains($0.name) && !hopeless.contains($0.name) }
            .compactMap { rule -> GrammarRule? in
                let alts = if case .choice(let alts) = rule.expr { alts } else { [rule.expr] }
                var bases: [GrammarExpr] = [], tails: [GrammarExpr] = []
                for alt in alts {
                    if case .sequence(let items) = alt, items.first == .nonterminal(rule.name) {
                        let tail = items.count == 2 ? items[1] : .sequence(Array(items.dropFirst()))
                        // Uma cauda que pode ser vazia viraria um laço que gira sem avançar.
                        if Self.leftmost(tail, nullable).nullable { return nil }
                        tails.append(tail)
                    } else if Self.leftmost(alt, nullable).names.contains(where: { $0 == rule.name || reaches($0, rule.name) }) {
                        return nil
                    } else {
                        bases.append(alt)
                    }
                }
                guard let base = bases.first, let tail = tails.first else { return nil }
                return GrammarRule(name: rule.name, expr: .sequence([
                    bases.count == 1 ? base : .choice(bases),
                    .repetition(tails.count == 1 ? tail : .choice(tails)),
                ]))
            }
    }

    public init(source: String, language: AppLanguage) throws {
        self.init(rules: try EBNF.parse(source, language: language))
    }

    private static func repeatsNothing(_ expr: GrammarExpr, _ nullable: Set<String>) -> Bool {
        switch expr {
        case .terminal, .range, .special, .nonterminal: false
        case .repetition(let e): leftmost(e, nullable).nullable || repeatsNothing(e, nullable)
        case .optional(let e): repeatsNothing(e, nullable)
        case .sequence(let items), .choice(let items): items.contains { repeatsNothing($0, nullable) }
        }
    }

    /// A expressão, ou alguma de dentro dela, passa em `check`.
    private static func contains(_ expr: GrammarExpr, where check: (GrammarExpr) -> Bool) -> Bool {
        if check(expr) { return true }
        return switch expr {
        case .terminal, .range, .special, .nonterminal: false
        case .optional(let e), .repetition(let e): contains(e, where: check)
        case .sequence(let items), .choice(let items): items.contains { contains($0, where: check) }
        }
    }

    /// Na ordem dos códigos, que é a da faixa. A de `String` normaliza os acentos.
    private static func inOrder(_ a: String, _ b: String) -> Bool {
        !b.unicodeScalars.lexicographicallyPrecedes(a.unicodeScalars)
    }

    /// Tudo o que `other` lê, `expr` também lê. Só diz sim quando dá para ver sem expandir as regras.
    private static func covers(_ expr: GrammarExpr, _ other: GrammarExpr) -> Bool {
        if expr == other { return true }
        guard case .range(let from, let to) = expr, from.count == 1, to.count == 1 else { return false }
        return switch other {
        case .terminal(let s): s.count == 1 && inOrder(from, s) && inOrder(s, to)
        case .range(let a, let b): a.count == 1 && b.count == 1 && inOrder(from, a) && inOrder(a, b) && inOrder(b, to)
        default: false
        }
    }

    private static func derivesText(_ expr: GrammarExpr, _ productive: Set<String>) -> Bool {
        switch expr {
        case .terminal, .range, .special, .optional, .repetition: true
        case .nonterminal(let n): productive.contains(n)
        case .choice(let alts): alts.contains { derivesText($0, productive) }
        case .sequence(let items): items.allSatisfy { derivesText($0, productive) }
        }
    }

    /// O primeiro (ou o último) símbolo de alguma alternativa é a regra `name`.
    private static func edge(_ expr: GrammarExpr, is name: String, last: Bool) -> Bool {
        switch expr {
        case .terminal, .range, .special: false
        case .nonterminal(let n): n == name
        case .optional(let e), .repetition(let e): edge(e, is: name, last: last)
        case .choice(let alts): alts.contains { edge($0, is: name, last: last) }
        case .sequence(let items): (last ? items.last : items.first).map { edge($0, is: name, last: last) } ?? false
        }
    }

    static func leftmost(_ expr: GrammarExpr, _ nullable: Set<String>) -> (names: Set<String>, nullable: Bool) {
        switch expr {
        case .terminal(let s): return ([], s.isEmpty)
        case .range, .special: return ([], false)
        case .nonterminal(let n): return ([n], nullable.contains(n))
        case .optional(let e), .repetition(let e): return (leftmost(e, nullable).names, true)
        case .choice(let alts):
            var names = Set<String>(), anyNullable = false
            for a in alts {
                let r = leftmost(a, nullable)
                names.formUnion(r.names)
                anyNullable = anyNullable || r.nullable
            }
            return (names, anyNullable)
        case .sequence(let items):
            var names = Set<String>()
            for item in items {
                let r = leftmost(item, nullable)
                names.formUnion(r.names)
                if !r.nullable { return (names, false) }
            }
            return (names, true)
        }
    }
}

/// A gramática da calculadora que a bancada analisa, do jeito que se escreve primeiro:
/// com recursão à esquerda.
public enum CalcGrammar {
    public static let fileName = "calc.gram"

    public static func source(for language: AppLanguage) -> String {
        switch language {
        case .en:
            """
            (* calc.gram: the workbench grammar *)
            expr   = expr ( "+" | "-" ) term | term ;
            term   = term ( "*" | "/" ) unary | unary ;
            unary  = "-" unary | power ;
            power  = factor "^" unary | factor ;
            factor = number | "(" expr ")" ;
            number = "0".."9" { "0".."9" } ;
            """
        case .pt:
            """
            (* calc.gram: a gramática da bancada *)
            expr     = expr ( "+" | "-" ) termo | termo ;
            termo    = termo ( "*" | "/" ) unario | unario ;
            unario   = "-" unario | potencia ;
            potencia = fator "^" unario | fator ;
            fator    = numero | "(" expr ")" ;
            numero   = "0".."9" { "0".."9" } ;
            """
        }
    }

}
