import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The lock board: on top, each object with its owners and queue, and a line from whoever waits to
/// whoever blocks; below, the commands in the order they arrived, with one lane per session,
/// striped while it waits. Everything you see comes from `LockScript`: the figure only writes the
/// commands and the notes.
///
///     FigureSteps(notes: notes) { LockBoard(script: script, step: $0, roles: ["A": "report"]) }
///
/// Object names come from the script and appear as they are: write them in the screen's language.
struct LockBoard: View {
    @Namespace private var space
    let script: LockScript
    let step: Int
    /// Each session's role in the story: "report", "migration".
    var roles: [String: String] = [:]
    /// The time of each step, to the right of the command.
    var clock: [String] = []
    /// What to say instead of what the board would say about a step.
    var remarks: [Int: String] = [:]
    var showsTimeline = true

    private var moment: LockScript.Moment { script.moments[step] }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                ForEach(names, id: \.self) { LockObjectCard(object: moment.table.object($0), table: moment.table, slots: slots, space: space) }
            }
            if showsTimeline { LockTimeline(script: script, step: step, roles: roles, clock: clock, remarks: remarks) }
        }
    }

    /// All the script's objects, so a card doesn't appear or disappear midway.
    private var names: [String] {
        script.moments.flatMap { $0.table.objects.map(\.name) }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    private var slots: Int {
        script.moments.flatMap { $0.table.objects.map { $0.owners.count + $0.queue.count } }.max() ?? 1
    }
}

/// The commands in the order they arrived, with one lane per session. A step without SQL shows only
/// what happened.
struct LockTimeline: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let script: LockScript
    let step: Int
    var roles: [String: String] = [:]
    var clock: [String] = []
    var remarks: [Int: String] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                ForEach(script.sessions, id: \.self) { session in
                    SessionBadge(session: session, side: 16).frame(width: SessionRail.width * scale.figureScale)
                }
            }
            .padding(.bottom, 2)
            ForEach(script.steps.indices, id: \.self) { index in
                row(index)
                    .opacity(index <= step ? 1 : 0)
                    .accessibilityHidden(index > step)
            }
        }
        .frame(maxWidth: 620 * scale.figureScale, alignment: .leading)
    }

    private func row(_ index: Int) -> some View {
        let item = script.steps[index]
        let failed = if case .fail = item.action { true } else { false }
        return HStack(spacing: 10) {
            HStack(spacing: 0) {
                ForEach(script.sessions, id: \.self) { session in
                    SessionRail(session: session, above: track(session, after: index - 1), below: index == step ? .closed : track(session, after: index),
                                dot: session == item.session, failed: failed)
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if let role = roles[item.session] {
                        FigureTitle(role, color: LabTimeline.color(of: item.session)).fixedSize()
                    }
                    FigureNote(remark(index), color: remarkColor(index))
                }
                if !item.sql.isEmpty { FigureSQL(item.sql, size: 11.5) }
            }
            .padding(.vertical, 5)
            Spacer(minLength: 4)
            if clock.indices.contains(index) {
                Text(verbatim: clock[index])
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize()
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(lang.t("Session \(item.session)", "Sessão \(item.session)") + (item.sql.isEmpty ? "" : ", \(item.sql)") + ", " + MarkdownText.plain(remark(index)))
    }

    private func track(_ session: String, after index: Int) -> SessionRail.Track {
        guard index >= 0 else { return .closed }
        let moment = script.moments[index]
        return moment.waiting[session] != nil ? .waiting : moment.open.contains(session) ? .open : .closed
    }

    private func remark(_ index: Int) -> String {
        if let text = remarks[index] { return text }
        let item = script.steps[index], moment = script.moments[index]
        if case .fail(let code, _) = item.action { return lang.t("gives up: `\(code)`", "desiste: `\(code)`") }
        let blockers = moment.table.blockers(of: item.session)
        if moment.waiting[item.session] != nil {
            return lang.t("waits for \(list(blockers))", "espera por \(list(blockers))")
        }
        if case .end = item.action {
            return moment.woken.isEmpty ? lang.t("lets go", "solta") : lang.t("lets go, and \(list(moment.woken)) goes in", "solta, e \(list(moment.woken)) \(moment.woken.count == 1 ? "entra" : "entram")")
        }
        return lang.t("goes in", "entra")
    }

    private func remarkColor(_ index: Int) -> Color {
        if case .fail = script.steps[index].action { return Theme.fail }
        return script.moments[index].waiting[script.steps[index].session] != nil ? Theme.warn : Theme.secondary
    }

    private func list(_ sessions: [String]) -> String { sessions.formatted(.list(type: .and).locale(lang.locale)) }
}

/// A locked object: the owners on the left, the queue on the right, and an arc from each waiting
/// chip to whoever blocks it. The solid arc goes to an owner; the dashed one, to whoever is ahead
/// in the queue.
struct LockObjectCard: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let object: LockTable.Object
    let table: LockTable
    let slots: Int
    let space: Namespace.ID
    @State private var width: CGFloat = 0

    private static let gap: CGFloat = 4
    private static let between: CGFloat = 11
    private static let empty: CGFloat = 20
    private static let margin: CGFloat = 10

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 8) {
            FigureTitle(object.name, mono: true)
            HStack(alignment: .top, spacing: Self.between) {
                region(lang.t("owners", "donos"), object.owners, waiting: false)
                region(lang.t("queue", "fila"), object.queue, waiting: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 26 * scale.figureScale)
            .overlayPreferenceValue(ClaimBounds.self) { bounds in
                GeometryReader { box in arcs(bounds, box) }
            }
        }
        .padding(Self.margin)
        .frame(maxWidth: 620 * scale.figureScale)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(Theme.hairline))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(object.name)
    }

    private var chip: CGFloat {
        let free = width - 2 * Self.margin - Self.between - Self.empty - Self.gap * CGFloat(slots)
        return min(max(free / CGFloat(max(slots, 1)), 40), 96 * scale.figureScale)
    }

    private func region(_ title: String, _ claims: [LockTable.Claim], waiting: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(Theme.label(10, scale: scale))
                .foregroundStyle(waiting && !claims.isEmpty ? Theme.warn : Theme.tertiary)
            HStack(alignment: .top, spacing: Self.gap) {
                if claims.isEmpty {
                    Text(verbatim: "–").foregroundStyle(Theme.tertiary).frame(width: Self.empty, height: height)
                        .accessibilityLabel(lang.t("nobody", "ninguém"))
                }
                ForEach(claims) { claim in
                    ClaimChip(claim: claim, waiting: waiting)
                        .frame(width: chip, height: height)
                        .matchedGeometryEffect(id: "\(object.name) \(claim.session) \(claim.mode.name)", in: space)
                        .anchorPreference(key: ClaimBounds.self, value: .bounds) { [claim: $0] }
                        .transition(.opacity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(lang.t("Session \(claim.session)", "Sessão \(claim.session)") + ", \(claim.mode.name)")
                        .accessibilityValue(waiting ? lang.t("waits for \(table.blockers(of: claim.session).joined(separator: ", "))", "espera por \(table.blockers(of: claim.session).joined(separator: ", "))") : lang.t("has it", "tem a trava"))
                }
            }
        }
    }

    private var height: CGFloat { 74 * scale.figureScale }

    private func arcs(_ bounds: [LockTable.Claim: Anchor<CGRect>], _ box: GeometryProxy) -> some View {
        ForEach(object.queue) { claim in
            ForEach(table.blockers(of: claim.session), id: \.self) { blocker in
                let owner = object.owners.first { $0.session == blocker }
                let ahead = object.queue.first { $0.session == blocker }
                if let from = bounds[claim], let target = (owner ?? ahead).flatMap({ bounds[$0] }) {
                    let a = box[from], b = box[target]
                    LockArc(from: CGPoint(x: a.midX + 9, y: a.maxY + 1), to: CGPoint(x: b.midX - 9, y: b.maxY + 2),
                            depth: min(10 + abs(a.midX - b.midX) * 0.07, 24) * scale.figureScale)
                        .stroke(Theme.warn, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round, dash: owner == nil ? [4, 3] : []))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// The session, the mode with one word per line and the padlock: closed for whoever holds it, an
/// hourglass for whoever waits.
private struct ClaimChip: View {
    @Environment(\.textScale) private var scale
    let claim: LockTable.Claim
    let waiting: Bool

    var body: some View {
        let tint = LabTimeline.color(of: claim.session)
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        VStack(spacing: 3) {
            HStack(spacing: 4) {
                SessionBadge(session: claim.session, side: 18)
                Image(systemName: waiting ? "hourglass" : "lock.fill")
                    .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .semibold))
                    .foregroundStyle(waiting ? Theme.warn : tint)
            }
            Text(verbatim: claim.mode.name.split(separator: " ").joined(separator: "\n"))
                .font(Theme.scaled(10, scale: scale, maxFactor: 1.4, weight: .semibold))
                .tracking(-0.2)
                .foregroundStyle(Theme.text)
                .multilineTextAlignment(.center)
                .lineSpacing(-1)
                .fixedSize()
        }
        .padding(.top, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(tint.opacity(waiting ? 0.05 : 0.2), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(waiting ? 0.6 : 0.8), style: StrokeStyle(lineWidth: 1.2, dash: waiting ? [4, 3] : [])))
    }
}

private struct ClaimBounds: PreferenceKey {
    static let defaultValue: [LockTable.Claim: Anchor<CGRect>] = [:]
    static func reduce(value: inout [LockTable.Claim: Anchor<CGRect>], nextValue: () -> [LockTable.Claim: Anchor<CGRect>]) {
        value.merge(nextValue()) { $1 }
    }
}

/// An arc below the chips, with the head at whoever blocks.
private struct LockArc: Shape {
    var from: CGPoint
    var to: CGPoint
    var depth: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(.init(from.x, from.y), .init(to.x, to.y)) }
        set {
            from = CGPoint(x: newValue.first.first, y: newValue.first.second)
            to = CGPoint(x: newValue.second.first, y: newValue.second.second)
        }
    }

    func path(in rect: CGRect) -> Path {
        Path { path in
            let floor = max(from.y, to.y) + depth
            let radius = min(8, abs(from.x - to.x) / 2, depth)
            let side: CGFloat = to.x < from.x ? -1 : 1
            path.move(to: from)
            path.addLine(to: CGPoint(x: from.x, y: floor - radius))
            path.addQuadCurve(to: CGPoint(x: from.x + side * radius, y: floor), control: CGPoint(x: from.x, y: floor))
            path.addLine(to: CGPoint(x: to.x - side * radius, y: floor))
            path.addQuadCurve(to: CGPoint(x: to.x, y: floor - radius), control: CGPoint(x: to.x, y: floor))
            path.addLine(to: to)
            path.move(to: CGPoint(x: to.x - 4, y: to.y + 5))
            path.addLine(to: to)
            path.addLine(to: CGPoint(x: to.x + 4, y: to.y + 5))
        }
    }
}
