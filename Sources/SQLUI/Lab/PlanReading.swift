import Foundation
import LearnCore
import LearnUI
import SQLCore

/// The plan's reading text, written from what the plan shows: the most expensive node by its own
/// time, the largest estimation error, what isn't an error and what work_mem would change.
enum PlanReading {
    static func html(_ plan: Plan, language lang: AppLanguage = .en) -> String {
        let nodes = plan.root.flattened.map(\.node)
        var parts: [String] = []

        let hasJoin = nodes.contains { $0.nodeType.contains("Join") || $0.nodeType == "Nested Loop" }
        let rows = plan.root.actualRows.map { Int($0.rounded()) } ?? 0
        let count = Numbers.integer(rows, language: lang)
        let delivered = rows == 1 ? lang.t("1 row", "1 linha") : lang.t("\(count) rows", "\(count) linhas")
        let root = code(plan.root.displayName)
        let writesOnly = plan.root.nodeType == "ModifyTable" && rows == 0
        let ending = writesOnly
            ? lang.t("until \(root) changes the table", "até o \(root) alterar a tabela")
            : lang.t("until \(root) returns \(delivered)", "até o \(root) devolver \(delivered)")
        parts.append(p(lang.t(
            "Every plan is a tree, read from the leaves up. Scans fetch rows from tables, "
                + (hasJoin ? "joins combine them, " : "")
                + "and each node passes its output to the node above, \(ending).",
            "Todo plano é uma árvore, e a leitura começa pelas folhas. Os scans buscam linhas nas tabelas, "
                + (hasJoin ? "os joins as combinam, " : "")
                + "e cada nó entrega o resultado ao nó acima, \(ending)."
        )))

        if let estimate = estimateParagraph(nodes, language: lang) { parts.append(estimate) }

        if let reread = nodes.first(where: { $0.rereadByMerge && ($0.actualRows ?? 0) > ($0.estimatedTotalRows ?? 0) }) {
            parts.append(rereadParagraph(reread, language: lang))
        }
        if let skipped = skippedParagraph(plan.root, language: lang) { parts.append(skipped) }
        if let off = nodes.first(where: \.disabled) { parts.append(disabledParagraph(off, language: lang)) }

        if let time = timeParagraph(nodes, plan: plan, language: lang) {
            parts.append("<h3>\(lang.t("Time is cumulative", "O tempo é acumulado"))</h3>")
            parts.append(time)
        }

        parts.append(memoryParagraph(nodes, language: lang))
        return parts.joined()
    }

    private static func estimateParagraph(_ nodes: [PlanNode], language lang: AppLanguage) -> String? {
        let measured = nodes.filter { $0.estimateError != nil }
        func factor(_ node: PlanNode) -> Double { node.estimateError ?? 1 }
        func isExact(_ node: PlanNode) -> Bool {
            PlanFormat.rows(node.estimatedTotalRows ?? 0) == PlanFormat.rows(node.actualRows ?? 0)
        }
        // 18 and 17.6 rows per run both show as 18: saying the node got it wrong contradicts the
        // numbers in the sentence.
        func looksExact(_ node: PlanNode) -> Bool {
            isExact(node) || perRun(node.estimatedRows ?? 0, language: lang) == perRun((node.actualRows ?? 0) / (node.loops ?? 1), language: lang)
        }
        let missed = measured.filter { !looksExact($0) }
        // An error propagates upward: among the nodes off by 10× or more, the deepest one is what matters.
        let source = measured.filter(\.estimateIsOff).filter { node in
            !node.flattened.dropFirst().contains { $0.node.estimateIsOff }
        }
        guard let worst = (!source.isEmpty ? source : missed.isEmpty ? measured : missed).max(by: { factor($0) < factor($1) }) else { return nil }
        let compare = lang.t("Compare the two row columns.", "Compare as duas colunas de linhas.")
        let suspect = lang.t(
            "When these numbers diverge by ten times or more, the whole plan becomes suspect, and the first remedy is usually \(code("ANALYZE")).",
            "Quando esses números divergem por dez vezes ou mais, o plano inteiro fica suspeito, e o primeiro remédio costuma ser um \(code("ANALYZE"))."
        )
        if measured.allSatisfy(isExact) {
            return p(lang.t(
                "\(compare) Every estimate matched the actual count. \(suspect)",
                "\(compare) Todas as estimativas bateram com o que veio. \(suspect)"
            ))
        }
        if missed.isEmpty {
            return p(lang.t(
                "\(compare) Apart from rounding, every estimate matched the actual count. \(suspect)",
                "\(compare) Fora o arredondamento, todas as estimativas bateram com o que veio. \(suspect)"
            ))
        }
        let times = factor(worst)
        if times == 1 {
            return p(lang.t(
                "\(compare) The estimates are right: the planner never estimates less than one row per execution, so a node that returned fewer is not an error. \(suspect)",
                "\(compare) As estimativas estão certas: o planner nunca estima menos de uma linha por execução, e um nó que devolveu menos que isso não errou. \(suspect)"
            ))
        }
        let loops = worst.loops ?? 1
        let estStr = perRun(worst.estimatedRows ?? 0, language: lang)
        let realStr = perRun((worst.actualRows ?? 0) / loops, language: lang)
        let pair = loops > 1
            ? lang.t("in each of its \(Numbers.integer(Int(loops), language: lang)) executions the planner estimated \(estStr) and got \(realStr) on average",
                     "em cada uma das \(Numbers.integer(Int(loops), language: lang)) execuções o planner estimou \(estStr) e vieram \(realStr) em média")
            : lang.t("the planner estimated \(estStr) and got \(realStr)", "o planner estimou \(estStr) e vieram \(realStr)")
        let name = code(worst.displayName)
        let fx = times.formatted(.number.precision(.fractionLength(times < 10 ? 1 : 0)).locale(lang.locale))
        if times < 1.5 {
            return p(lang.t(
                "\(compare) Even in its least accurate node, \(name), \(pair): a solid estimate. \(suspect)",
                "\(compare) Até no nó em que mais errou, o \(name), \(pair): uma boa estimativa. \(suspect)"
            ))
        }
        if times < 10 {
            return p(lang.t(
                "\(compare) The largest gap is in \(name): \(pair), a \(fx)× error, still tolerable. \(suspect)",
                "\(compare) O maior desvio está no \(name): \(pair), um erro de \(fx)×, ainda tolerável. \(suspect)"
            ))
        }
        let above = worst.id == 0
            ? lang.t("It is the top of the plan, so nothing else was chosen from this number.",
                     "Ele é o topo do plano, então nenhuma outra escolha saiu desse número.")
            : lang.t("Everything above that node (join algorithm, join order, memory allocation) was chosen based on a wrong number.",
                     "Tudo o que fica acima desse nó (o tipo de join, a ordem, a memória pedida) foi escolhido em cima de um número errado.")
        return p(lang.t(
            "\(compare) In \(name), \(pair): a \(fx)× error, highlighted in orange. \(above) \(remedy(worst, language: lang))",
            "\(compare) No \(name), \(pair): um erro de \(fx)×, marcado em laranja. \(above) \(remedy(worst, language: lang))"
        ))
    }

    /// Not every wrong number comes from statistics: for a function and for a recursion, the
    /// planner uses a fixed formula, and an ANALYZE changes nothing.
    private static func remedy(_ node: PlanNode, language lang: AppLanguage) -> String {
        switch node.nodeType {
        case "Function Scan", "ProjectSet", "Table Function Scan":
            lang.t(
                "\(code("ANALYZE")) does not help here: a function has no statistics, and the planner uses the \(code("ROWS")) it was declared with (1,000 when nobody says otherwise). For a function of yours, set that number with \(code("ALTER FUNCTION … ROWS")).",
                "O \(code("ANALYZE")) não ajuda aqui: uma função não tem estatísticas, e o planner usa o \(code("ROWS")) com que ela foi declarada (1.000 quando ninguém diz outra coisa). Numa função sua, acerte esse número com \(code("ALTER FUNCTION … ROWS"))."
            )
        case "Recursive Union", "WorkTable Scan":
            lang.t(
                "\(code("ANALYZE")) does not help here: the planner cannot know how many rounds the recursion takes, and assumes that each one works on ten times the rows of the starting query.",
                "O \(code("ANALYZE")) não ajuda aqui: o planner não tem como saber quantas voltas a recursão dá, e supõe que cada uma trabalha com dez vezes as linhas da consulta inicial."
            )
        default:
            lang.t(
                "The first remedy is usually \(code("ANALYZE")); when columns are correlated, \(code("CREATE STATISTICS")).",
                "O primeiro remédio costuma ser um \(code("ANALYZE")); quando as colunas são correlacionadas, \(code("CREATE STATISTICS"))."
            )
        }
    }

    /// Rows per run: with loops, the average can be 0.9.
    private static func perRun(_ value: Double, language lang: AppLanguage) -> String {
        value >= 10 || value.rounded() == value
            ? PlanFormat.rows(value, language: lang)
            : value.formatted(.number.precision(.fractionLength(0...2)).locale(lang.locale))
    }

    private static func rereadParagraph(_ node: PlanNode, language lang: AppLanguage) -> String {
        let est = PlanFormat.rows(node.estimatedTotalRows ?? 0, language: lang), real = PlanFormat.rows(node.actualRows ?? 0, language: lang)
        return p(lang.t(
            "\(code(node.displayName)) shows \(est) → \(real), and that is not an estimate error. It is the inner side of the Merge Join: when the other side repeats a key, the join goes back and reads the matching rows again, and \(code("EXPLAIN")) counts each reread.",
            "O \(code(node.displayName)) mostra \(est) → \(real), e isso não é erro de estimativa. Ele é o lado interno do Merge Join: quando o outro lado repete uma chave, o join volta e lê de novo as linhas que casam, e o \(code("EXPLAIN")) conta cada releitura."
        ))
    }

    private static func skippedParagraph(_ root: PlanNode, language lang: AppLanguage) -> String? {
        for (parent, _) in root.flattened where !parent.neverExecuted {
            guard let skipped = parent.children.first(where: \.neverExecuted) else { continue }
            let empty = parent.children.first { !$0.neverExecuted && $0.actualRows == 0 && !["InitPlan", "SubPlan"].contains($0.parentRelationship) }
            let isJoin = parent.nodeType.hasSuffix("Join") || parent.nodeType == "Nested Loop" || parent.nodeType == "SetOp"
            let why: String
            if parent.raw["One-Time Filter"] != nil {
                why = lang.t("the condition of \(code(parent.displayName)) does not depend on any row, and it was already false",
                             "a condição do \(code(parent.displayName)) não depende de linha nenhuma, e já deu falso")
            } else if isJoin, let empty {
                why = lang.t("the other side, \(code(empty.displayName)), returned no rows, and there was nothing left to match",
                             "o outro lado, o \(code(empty.displayName)), não devolveu nenhuma linha, e não havia com o que casar")
            } else {
                why = lang.t("the node above it never asked it for a row", "o nó acima dele não chegou a pedir nenhuma linha")
            }
            return p(lang.t("\(code(skipped.displayName)) was never executed: \(why).",
                            "O \(code(skipped.displayName)) nem chegou a rodar (never executed): \(why)."))
        }
        return nil
    }

    private static func disabledParagraph(_ node: PlanNode, language lang: AppLanguage) -> String {
        p(lang.t(
            "\(code(node.displayName)) is marked \(code("Disabled: true")): its type is turned off, and it was used anyway. The \(code("enable_*")) settings discourage a node type, they do not forbid it, and the planner falls back to it when no other plan answers the query.",
            "O \(code(node.displayName)) está marcado com \(code("Disabled: true")): o tipo dele está desligado, e foi usado mesmo assim. Os parâmetros \(code("enable_*")) desencorajam um tipo de nó, não o proíbem, e o planner volta a ele quando nenhum outro plano responde à consulta."
        ))
    }

    private static func timeParagraph(_ nodes: [PlanNode], plan: Plan, language lang: AppLanguage) -> String? {
        guard let top = nodes.max(by: { ($0.exclusiveTime ?? 0) < ($1.exclusiveTime ?? 0) }),
              let own = top.exclusiveTime, let total = top.actualTime
        else { return nil }
        let share = plan.executionTime.flatMap { $0 > 0 ? Int((own / $0 * 100).rounded()) : nil }
        let shareText = share.map { lang.t(", \($0)% of execution", ", \($0)% da execução") } ?? ""
        let kids = top.children.filter { $0.parentRelationship != "InitPlan" }.compactMap(\.actualTime)
        // A CTE or InitPlan that ran inside the node is subtracted too, but doesn't appear as its child.
        let adds = abs(total - kids.reduce(0, +) - own) < 0.0005
        if kids.isEmpty || !adds {
            let ownStr = Numbers.ms(own, language: lang)
            let place = top.relation.map { lang.t(" on \(code($0))", " em \(code($0))") } ?? ""
            return p(lang.t(
                "Each row shows the node's time plus its children's. The most expensive node by self-time alone is \(code(top.displayName))\(place): \(ownStr)\(shareText). Hover over a node to see its exclusive share on the bar, or click to inspect details.",
                "Cada linha mostra o tempo do nó somado ao dos filhos. O nó mais caro, contando só o trabalho dele, é o \(code(top.displayName))\(place): \(ownStr)\(shareText). Passe o mouse sobre um nó para ver a parte só dele na barra, ou clique para abrir os detalhes."
            ))
        }
        // With EXPLAIN's three decimal places, the arithmetic adds up: rounded, 0.31 minus 0.12
        // could give 0.20.
        func exact(_ ms: Double) -> String {
            ms.formatted(.number.precision(.fractionLength(3)).locale(lang.locale)) + " ms"
        }
        let totalStr = exact(total), ownStr = exact(own)
        let list = kids.map(exact).joined(separator: lang.t(" and ", " e "))
        let which = kids.count == 1
            ? lang.t("its child", "o filho")
            : (kids.count == 2 ? lang.t("both children", "os dois filhos") : lang.t("its \(kids.count) children", "os \(kids.count) filhos"))
        var text = lang.t(
            "The \(totalStr) of \(code(top.displayName)) includes its children. Subtracting \(which) (\(list)) leaves \(ownStr) for the node's own work\(shareText): it is the most expensive node in the plan",
            "Os \(totalStr) do \(code(top.displayName)) incluem os filhos. Tirando \(which) (\(list)), sobram \(ownStr) para o trabalho do próprio nó\(shareText): é o nó mais caro do plano"
        )
        if top.children.contains(where: { $0.nodeType.contains("Scan") }) {
            text += lang.t(", not the scan that looked guilty", ", e não o scan que parecia culpado")
        }
        return p(text + lang.t(
            ". Hover over a node to see its exclusive share on the bar, or click to inspect details.",
            ". Passe o mouse sobre um nó para ver a parte só dele na barra, ou clique para abrir os detalhes."
        ))
    }

    private static func memoryParagraph(_ nodes: [PlanNode], language lang: AppLanguage) -> String {
        for node in nodes {
            if node.raw["Sort Space Type"]?.string == "Disk" {
                let method = node.raw["Sort Method"]?.string ?? "external merge"
                return p(lang.t(
                    "\(code(node.displayName)) did not fit in \(code("work_mem")) and spilled to disk (\(method)). Increase work_mem in the inspector to watch the method switch back to quicksort.",
                    "O \(code(node.displayName)) não coube no \(code("work_mem")) e ordenou em disco (\(method)). Aumente o work_mem ao lado e veja o método virar quicksort."
                ))
            }
            if node.raw["Storage"]?.string == "Disk" {
                return p(lang.t(
                    "\(code(node.displayName)) keeps rows to read them again, and they did not fit in \(code("work_mem")): they went to disk. Increase work_mem in the inspector to keep them in memory.",
                    "O \(code(node.displayName)) guarda linhas para ler de novo, e elas não couberam no \(code("work_mem")): foram para o disco. Aumente o work_mem ao lado para que fiquem na memória."
                ))
            }
            if let batches = node.raw["Hash Batches"]?.int ?? node.raw["HashAgg Batches"]?.int, batches > 1 {
                return p(lang.t(
                    "\(code(node.displayName)) did not fit in \(code("work_mem")) and split into \(batches) batches, spilling the excess to disk. Increase work_mem in the inspector to see batches drop back to 1.",
                    "O \(code(node.displayName)) não coube no \(code("work_mem")) e foi dividido em \(batches) lotes, gravando o excedente em disco. Aumente o work_mem ao lado e veja os lotes voltarem a 1."
                ))
            }
        }
        // A top-N keeps only the LIMIT's rows: it doesn't go to disk. A hash can use twice work_mem.
        let users = nodes.compactMap { node -> (node: PlanNode, needs: Int)? in
            switch node.nodeType {
            case "Hash", "Aggregate": node.raw["Peak Memory Usage"]?.int.map { (node, $0 / 2) }
            case "Sort" where node.raw["Sort Method"]?.string != "top-N heapsort": node.raw["Sort Space Used"]?.int.map { (node, $0) }
            default: nil
            }
        }
        if let top = users.max(by: { $0.needs < $1.needs }), top.needs > PlannerSettings.workMemSteps[0] {
            let name = code(top.node.displayName), size = PlannerSettings.memory(top.needs, language: lang)
            return p(lang.t(
                "\(name) fits in \(code("work_mem")). Lower work_mem in the inspector to less than about \(size) to see it spill to disk.",
                "O \(name) coube no \(code("work_mem")). Baixe o work_mem ao lado para menos de uns \(size) e veja quando ele passa a usar o disco."
            ))
        }
        if nodes.contains(where: { ["Hash", "Sort", "Aggregate", "Incremental Sort"].contains($0.nodeType) }) {
            return p(lang.t(
                "This plan needs so little memory that not even the smallest \(code("work_mem")) in the inspector changes it. To see a sort spill to disk, measure \(code("SELECT * FROM c16.sales ORDER BY total")), with 120,000 rows, and move work_mem up and down.",
                "Este plano usa tão pouca memória que nem o menor \(code("work_mem")) ao lado muda alguma coisa. Para ver uma ordenação ir para o disco, meça \(code("SELECT * FROM c16.sales ORDER BY total")), com 120.000 linhas, e aumente e diminua o work_mem."
            ))
        }
        return p(lang.t(
            "Toggle an index or node type off in the inspector: the plan re-runs immediately so you can see what the planner picks instead.",
            "Desligue um índice ou um tipo de nó ao lado: o plano é medido de novo na hora, e dá para ver o que o planner escolhe no lugar."
        ))
    }

    private static func p(_ text: String) -> String { "<p>\(text)</p>" }

    private static func code(_ text: String) -> String { "<code>\(escape(text))</code>" }

    private static func escape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
    }
}
