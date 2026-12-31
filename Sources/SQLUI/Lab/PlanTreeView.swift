import SQLCore
import LearnCore
import LearnUI
import SwiftUI

/// The plan tree (EXPLAIN ANALYZE): one node per row, indented by depth, with estimated → actual
/// rows and cumulative time. Clicking a node opens its details. The sizes come from the width the
/// tree has (`PlanColumns`); it never scrolls on its own.
struct PlanTreeView: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let plan: Plan

    @State private var expanded: Set<Int> = []
    @State private var hovered: Int?
    @State private var width: CGFloat = 600

    private var columns: PlanColumns {
        PlanColumns(width: width, depth: plan.root.flattened.map(\.depth).max() ?? 0, factor: min(max(scale, 1), 1.35))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            rows
            Divider().overlay(Theme.hairline)
            PlanStats(plan: plan)
                .padding(.top, 12)
            PlanColorLegend()
                .padding(.top, 10)
        }
        .onChange(of: plan.nodeNames) { expanded = [] }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var header: some View {
        let compact = columns.bar == 0
        return HStack(spacing: PlanColumns.spacing) {
            LabelText(lang.t("Node", "Nó"))
                .frame(maxWidth: .infinity, alignment: .leading)
            LabelText(compact ? lang.t("Est. → actual", "Est. → reais") : lang.t("Rows est. → actual", "Linhas est. → reais"))
                .frame(width: columns.rows, alignment: .trailing)
            LabelText(compact ? lang.t("Time", "Tempo") : lang.t("Total time", "Tempo acumulado"))
                .frame(width: columns.times, alignment: .trailing)
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 7)
    }

    private var rows: some View {
        let items = plan.root.flattened
        let longest = items.compactMap(\.node.actualTime).max() ?? 0
        let columns = columns
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(items, id: \.node.id) { item in
                PlanRow(
                    node: item.node,
                    depth: item.depth,
                    longest: longest,
                    columns: columns,
                    expanded: expanded.contains(item.node.id),
                    hovered: hovered == item.node.id
                )
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(expanded.contains(item.node.id)
                                   ? lang.t("Collapses node details", "Fecha os detalhes do nó")
                                   : lang.t("Expands node details", "Abre os detalhes do nó"))
                .onTapGesture {
                    let toggle = {
                        if expanded.contains(item.node.id) { expanded.remove(item.node.id) } else { expanded.insert(item.node.id) }
                    }
                    if reduceMotion { toggle() } else { withAnimation(.smooth(duration: 0.2), toggle) }
                }
                .onHover { inside in
                    if inside { hovered = item.node.id } else if hovered == item.node.id { hovered = nil }
                }
            }
        }
    }
}

/// The column sizes for the tree's width. The time bar grows with it and disappears in a narrow
/// column, and the indent per level shrinks in a deep plan: what must not truncate is the node
/// name. When even then the deepest one doesn't fit, the numbers move below the name.
private struct PlanColumns {
    static let spacing: CGFloat = 14

    let rows: CGFloat
    let bar: CGFloat
    let time: CGFloat
    let indent: CGFloat
    let stacked: Bool

    var times: CGFloat { bar > 0 ? bar + 8 + time : time }

    init(width: CGFloat, depth: Int, factor: CGFloat) {
        let compact = width < 520 * factor
        rows = (compact ? 104 : 146) * factor
        time = 58 * factor
        bar = compact ? 0 : min(max(84, (width - 520 * factor) * 0.3), 320)
        // The triangle, the color and a name like "Incremental Sort" or "Hash Right Join".
        let name = 154 * factor
        let beside = width - 12 - 2 * Self.spacing - rows - (bar > 0 ? bar + 8 + time : time)
        stacked = beside - CGFloat(depth) * 6 < name
        let room = (stacked ? width - 12 : beside) - name
        indent = depth > 0 ? min(14 * factor, max(4, room / CGFloat(depth))) : 0
    }
}

private struct PlanRow: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let node: PlanNode
    let depth: Int
    let longest: Double
    let columns: PlanColumns
    let expanded: Bool
    let hovered: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Divider().overlay(Theme.hairline)
            Group {
                if columns.stacked {
                    VStack(alignment: .leading, spacing: 2) {
                        name
                        metrics.padding(.leading, indent + 30)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: PlanColumns.spacing) {
                        name.frame(maxWidth: .infinity, alignment: .leading)
                        metrics
                    }
                }
            }
            .frame(minHeight: 27)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(hovered ? Theme.hover : .clear, in: RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous))
            .help(helpText)
            if expanded {
                PlanNodeDetails(node: node)
                    .padding(.leading, indent + 26)
                    .padding(.trailing, 6)
                    .padding(.bottom, 10)
                    .transition(.opacity)
            }
        }
    }

    private var indent: CGFloat { CGFloat(depth) * columns.indent }

    private var metrics: some View {
        HStack(alignment: .firstTextBaseline, spacing: PlanColumns.spacing) {
            rowCounts
                .frame(width: columns.stacked ? nil : columns.rows, alignment: .trailing)
            HStack(spacing: 8) {
                if columns.bar > 0 {
                    TimeBar(total: fraction(node.actualTime), exclusive: hovered || expanded ? fraction(node.exclusiveTime) : nil, color: color)
                        .frame(width: columns.bar, height: 5)
                }
                Text(node.actualTime.map { Numbers.ms($0, language: lang) } ?? "—")
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .frame(width: columns.stacked ? nil : columns.time, alignment: .trailing)
            }
        }
    }

    private var name: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: "chevron.right")
                .font(Theme.scaled(10, scale: scale, maxFactor: 1.35, weight: .bold))
                .foregroundStyle(Theme.secondary)
                .rotationEffect(.degrees(expanded ? 90 : 0))
                .frame(width: 8)
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 8, height: 8)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] + 1 }
            // The node's condition moves to the line below when it doesn't fit beside the name.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    title
                    if !node.subtitle.isEmpty { subtitle.lineLimit(1) }
                }
                VStack(alignment: .leading, spacing: 2) {
                    title
                    if !node.subtitle.isEmpty {
                        subtitle
                            .lineLimit(expanded ? nil : 3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(.leading, indent)
    }

    private var title: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Text(node.displayName)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.35, weight: .bold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
                .fixedSize()
            if let loops = node.loops, loops > 1 {
                let count = Numbers.integer(Int(loops), language: lang)
                Text("×\(count)")
                    .font(Theme.scaled(10, scale: scale, maxFactor: 1.35, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize()
                    .help(lang.t("This node ran \(count) times; rows and time sum across all loops", "O nó rodou \(count) vezes; linhas e tempo somam todas elas"))
            }
        }
    }

    private var subtitle: some View {
        Text(node.subtitle)
            .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, design: .monospaced))
            .foregroundStyle(Theme.secondary)
    }

    private var rowCounts: some View {
        let estimate = node.estimatedTotalRows
        let warn = node.estimateIsOff
        return HStack(spacing: 4) {
            if node.neverExecuted {
                Text(lang.t("never run", "não rodou")).foregroundStyle(Theme.secondary)
            } else {
                Text(estimate.map { PlanFormat.rows($0, language: lang) } ?? "—").foregroundStyle(Theme.secondary)
                Text("→").foregroundStyle(Theme.tertiary)
                Text(node.actualRows.map { PlanFormat.rows($0, language: lang) } ?? "—").foregroundStyle(warn ? Theme.warn : Theme.text)
                if warn {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(Theme.scaled(10, scale: scale, maxFactor: 1.35))
                        .foregroundStyle(Theme.warn)
                }
            }
        }
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, design: .monospaced))
        .lineLimit(1)
    }

    private var color: Color { PlanFormat.color(of: node) }

    private func fraction(_ value: Double?) -> Double {
        guard let value, longest > 0 else { return 0 }
        return min(1, value / longest)
    }

    private var helpText: String {
        guard !node.neverExecuted else { return lang.t("This node was never executed", "Este nó não chegou a executar (never executed)") }
        let own = node.exclusiveTime.map { Numbers.ms($0, language: lang) } ?? "—"
        var parts = [lang.t("\(own) in this node alone, excluding children", "\(own) só neste nó, sem os filhos")]
        if node.disabled { parts.append(lang.t("type turned off by enable_*, used anyway", "tipo desligado por enable_*, usado mesmo assim")) }
        if node.estimateIsOff { parts.append(lang.t("estimate off by 10× or more", "estimativa errada por 10× ou mais")) }
        return parts.joined(separator: " · ")
    }
}

/// Thin bar for cumulative time; with the node focused, its own share is stronger.
private struct TimeBar: View {
    let total: Double
    let exclusive: Double?
    let color: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.track)
                Capsule()
                    .fill(color.opacity(exclusive == nil ? 0.9 : 0.35))
                    .frame(width: max(total > 0 ? 2 : 0, geo.size.width * total))
                if let exclusive {
                    Capsule()
                        .fill(color)
                        .frame(width: max(exclusive > 0 ? 2 : 0, geo.size.width * exclusive))
                }
            }
        }
    }
}

/// What an open node shows: own time, loops, cost, buffers and the conditions.
private struct PlanNodeDetails: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let node: PlanNode

    var body: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 4) {
            if node.neverExecuted {
                line(lang.t("execution", "execução"), lang.t("never executed", "não rodou (never executed)"))
            } else if let exclusive = node.exclusiveTime {
                line(lang.t("self time", "só neste nó"), Numbers.ms(exclusive, language: lang))
            }
            if node.disabled {
                line("Disabled", lang.t("true (its enable_* is off, and no other plan was left)", "true (o enable_* dele está desligado, e não sobrou outro plano)"))
            }
            if let loops = node.loops, loops > 1 {
                line("loops", Numbers.integer(Int(loops), language: lang) + perLoop)
            }
            if let cost = node.totalCost {
                line(lang.t("estimated cost", "custo estimado"), PlanFormat.cost(node.startupCost, language: lang) + " .. " + PlanFormat.cost(cost, language: lang))
            }
            if node.sharedHit != nil || node.sharedRead != nil {
                line("buffers", "\(Numbers.integer(node.sharedHit ?? 0, language: lang)) hit · \(Numbers.integer(node.sharedRead ?? 0, language: lang)) read")
            }
            ForEach(Array(Plan.details(for: node, language: lang).enumerated()), id: \.offset) { _, d in
                line(d.label, d.value)
            }
        }
        .well()
        .textSelection(.enabled)
    }

    private var perLoop: String {
        guard let loops = node.loops, loops > 1, let est = node.estimatedRows, let real = node.actualRows else { return "" }
        let e = PlanFormat.rows(est, language: lang)
        let each = real / loops
        let r = each < 10 ? each.formatted(.number.precision(.fractionLength(0...2)).locale(lang.locale)) : PlanFormat.rows(each, language: lang)
        return r == "1" ? lang.t(" · per loop: \(e) → 1 row", " · por loop: \(e) → 1 linha") : lang.t(" · per loop: \(e) → \(r) rows", " · por loop: \(e) → \(r) linhas")
    }

    private func line(_ label: String, _ value: String) -> some View {
        GridRow {
            Text(label)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                .foregroundStyle(Theme.secondary)
                .gridColumnAlignment(.trailing)
            Text(value)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35, design: .monospaced))
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Footer: planning, execution, rows returned and buffers.
private struct PlanStats: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let plan: Plan

    var body: some View {
        let planning = stat(lang.t("Planning", "Planejamento"), plan.planningTime.map { Numbers.ms($0, language: lang) } ?? "—")
        let execution = stat(lang.t("Execution", "Execução"), plan.executionTime.map { Numbers.ms($0, language: lang) } ?? "—")
        let rows = stat(lang.t("Rows", "Linhas"), plan.root.actualRows.map { PlanFormat.rows($0, language: lang) } ?? "—")
        let buffers = stat("Buffers", "\(Numbers.integer(plan.totalSharedHit, language: lang)) hit · \(Numbers.integer(plan.totalSharedRead, language: lang)) read")
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 16) {
                planning
                separator
                execution
                separator
                rows
                separator
                buffers
            }
            Grid(alignment: .topLeading, horizontalSpacing: 24, verticalSpacing: 10) {
                GridRow { planning; execution }
                GridRow { rows; buffers }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var separator: some View {
        Rectangle().fill(Theme.hairline).frame(width: 1)
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LabelText(title)
            Text(value)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.35, weight: .bold))
                .foregroundStyle(Theme.text)
                .lineLimit(1)
        }
    }
}

/// Color legend for the plan's node types.
private struct PlanColorLegend: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale

    var body: some View {
        FlowLayout(spacing: 12) {
            swatch(TokenPalette.type, lang.t("scan", "leitura (scan)"))
            swatch(TokenPalette.keyword, "join")
            swatch(TokenPalette.number, lang.t("sort / aggregate", "ordena / agrupa"))
            swatch(TokenPalette.identifier, lang.t("other", "outros"))
        }
    }

    private func swatch(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 8, height: 8)
            Text(text)
                .font(Theme.scaled(11, scale: scale, maxFactor: 1.35))
                .foregroundStyle(Theme.secondary)
        }
    }
}

enum PlanFormat {
    static func rows(_ value: Double, language: AppLanguage = .en) -> String {
        Numbers.integer(Int(value.rounded()), language: language)
    }

    static func cost(_ value: Double?, language: AppLanguage = .en) -> String {
        guard let value else { return "?" }
        return value.formatted(.number.precision(.fractionLength(2)).locale(language.locale))
    }

    /// Scans in teal, joins in lilac, whatever sorts, groups or stores in orange, the rest in blue.
    static func color(of node: PlanNode) -> Color {
        let type = node.nodeType
        if type.contains("Scan") { return TokenPalette.type }
        if type.contains("Join") || type == "Nested Loop" { return TokenPalette.keyword }
        if ["Sort", "Incremental Sort", "Aggregate", "Hash", "Group", "WindowAgg", "Unique", "Materialize", "Memoize", "SetOp"].contains(type) {
            return TokenPalette.number
        }
        return TokenPalette.identifier
    }
}
