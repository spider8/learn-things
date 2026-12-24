import Foundation
import LearnCore
import LearnUI
import SQLCore

/// O texto de leitura do plano, escrito a partir do que ele mostra: o nó mais caro pelo tempo só
/// dele, o maior erro de estimativa e o que o work_mem mudaria.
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

        if let skipped = nodes.first(where: \.neverExecuted) {
            parts.append(p(lang.t(
                "\(code(skipped.displayName)) was never executed: the node above it already had what it needed before asking for any rows.",
                "O \(code(skipped.displayName)) nem chegou a rodar (never executed): o nó acima dele já tinha o que precisava antes de pedir alguma linha."
            )))
        }

        if let time = timeParagraph(nodes, plan: plan, language: lang) {
            parts.append("<h3>\(lang.t("Time is cumulative", "O tempo é acumulado"))</h3>")
            parts.append(time)
        }

        parts.append(memoryParagraph(nodes, language: lang))
        return parts.joined()
    }

    private static func estimateParagraph(_ nodes: [PlanNode], language lang: AppLanguage) -> String? {
        // O INSERT, o UPDATE e o DELETE não devolvem linhas: 0 → 0 não é uma boa estimativa.
        let measured = nodes.filter { $0.estimateError != nil && $0.nodeType != "ModifyTable" }
        guard let worst = measured.max(by: { ($0.estimateError ?? 1) < ($1.estimateError ?? 1) }),
              let est = worst.estimatedTotalRows, let real = worst.actualRows, let factor = worst.estimateError
        else { return nil }
        let estStr = PlanFormat.rows(est, language: lang)
        let realStr = PlanFormat.rows(real, language: lang)
        let pair = lang.t("the planner estimated \(estStr) and got \(realStr)", "o planner estimou \(estStr) e vieram \(realStr)")
        let suspect = lang.t(
            "When these numbers diverge by ten times or more, the whole plan becomes suspect, and the first remedy is usually \(code("ANALYZE")).",
            "Quando esses números divergem por dez vezes ou mais, o plano inteiro fica suspeito, e o primeiro remédio costuma ser um \(code("ANALYZE"))."
        )
        let fx = factor.formatted(.number.precision(.fractionLength(factor < 10 ? 1 : 0)).locale(lang.locale))
        if factor < 1.5 {
            return p(lang.t(
                "Compare the two row columns. Even in its least accurate node, \(code(worst.displayName)), \(pair): a solid estimate. \(suspect)",
                "Compare as duas colunas de linhas. Até no nó em que mais errou, o \(code(worst.displayName)), \(pair): uma boa estimativa. \(suspect)"
            ))
        }
        if factor < 10 {
            return p(lang.t(
                "Compare the two row columns. The largest gap is in \(code(worst.displayName)): \(pair), a \(fx)× error — still tolerable. \(suspect)",
                "Compare as duas colunas de linhas. O maior desvio está no \(code(worst.displayName)): \(pair), um erro de \(fx)×, ainda tolerável. \(suspect)"
            ))
        }
        return p(lang.t(
            "Compare the two row columns. In \(code(worst.displayName)), \(pair): a \(fx)× error, highlighted in orange. Everything above that node (join algorithm, join order, memory allocation) was chosen based on a wrong number. The first remedy is usually \(code("ANALYZE")); when columns are correlated, \(code("CREATE STATISTICS")).",
            "Compare as duas colunas de linhas. No \(code(worst.displayName)) \(pair): um erro de \(fx)×, marcado em laranja. Tudo o que fica acima desse nó (o tipo de join, a ordem, a memória pedida) foi escolhido em cima de um número errado. O primeiro remédio costuma ser um \(code("ANALYZE")); quando as colunas são correlacionadas, \(code("CREATE STATISTICS"))."
        ))
    }

    private static func timeParagraph(_ nodes: [PlanNode], plan: Plan, language lang: AppLanguage) -> String? {
        guard let top = nodes.max(by: { ($0.exclusiveTime ?? 0) < ($1.exclusiveTime ?? 0) }),
              let own = top.exclusiveTime, let total = top.actualTime
        else { return nil }
        let share = plan.executionTime.flatMap { $0 > 0 ? Int((own / $0 * 100).rounded()) : nil }
        let shareText = share.map { lang.t(", \($0)% of execution", ", \($0)% da execução") } ?? ""
        let kids = top.children.compactMap(\.actualTime)
        if kids.isEmpty {
            let ownStr = Numbers.ms(own, language: lang)
            let place = top.relation.map { lang.t(" on \(code($0))", " em \(code($0))") } ?? ""
            return p(lang.t(
                "Each row shows the node's time plus its children's. The most expensive node by self-time alone is \(code(top.displayName))\(place): \(ownStr)\(shareText). Hover over a node to see its exclusive share on the bar, or click to inspect details.",
                "Cada linha mostra o tempo do nó somado ao dos filhos. O nó mais caro, contando só o trabalho dele, é o \(code(top.displayName))\(place): \(ownStr)\(shareText). Passe o mouse sobre um nó para ver a parte só dele na barra, ou clique para abrir os detalhes."
            ))
        }
        // Com as três casas do EXPLAIN, a conta fecha: arredondada, 0,31 menos 0,12 podia dar 0,20.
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
            if let batches = node.raw["Batches"]?.int ?? node.raw["Hash Batches"]?.int, batches > 1 {
                return p(lang.t(
                    "\(code(node.displayName)) did not fit in \(code("work_mem")) and split into \(batches) batches, spilling the excess to disk. Increase work_mem in the inspector to see batches drop back to 1.",
                    "O \(code(node.displayName)) não coube no \(code("work_mem")) e foi dividido em \(batches) lotes, gravando o excedente em disco. Aumente o work_mem ao lado e veja os lotes voltarem a 1."
                ))
            }
        }
        // Um top-N guarda só as linhas do LIMIT: não vai a disco. O hash pode usar o dobro do work_mem.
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
                "This plan needs so little memory that not even the smallest \(code("work_mem")) in the inspector changes it. To see a sort spill to disk, measure \(code("SELECT * FROM c16.vendas ORDER BY total")), with 120,000 rows, and move work_mem up and down.",
                "Este plano usa tão pouca memória que nem o menor \(code("work_mem")) ao lado muda alguma coisa. Para ver uma ordenação ir para o disco, meça \(code("SELECT * FROM c16.vendas ORDER BY total")), com 120.000 linhas, e aumente e diminua o work_mem."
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
