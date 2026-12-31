import LearnCore
import LearnUI
import SwiftUI

/// "Six decades": the milestones of parsing on a line drawn to scale. Each one opens the technique's chapter.
struct TimelineDemo: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.demoRoom) private var room
    @Environment(\.openURL) private var openURL
    @State private var hovered: Int?

    private struct Milestone: Identifiable {
        let years: ClosedRange<Int>
        let name: String
        let chapter: String
        /// The label's row: negative ones sit above the axis; the larger the absolute value, the
        /// farther. Neighbors climb in a staircase, so no wire passes behind another's label.
        let level: Int
        var id: String { name }
        var when: String { years.count == 1 ? "\(years.lowerBound)" : "\(years.lowerBound)–\(years.upperBound % 100 < 10 ? "0" : "")\(years.upperBound % 100)" }
        var middle: CGFloat { CGFloat(years.lowerBound + years.upperBound) / 2 }
    }

    private var milestones: [Milestone] {
        [
            .init(years: 1960...1960, name: "BNF (ALGOL 60)", chapter: "gramaticas", level: -3),
            .init(years: 1965...1965, name: "LR (Knuth)", chapter: "lr", level: 3),
            .init(years: 1968...1968, name: "Earley, LL(k)", chapter: "generalizados", level: -2),
            .init(years: 1969...1969, name: "LALR (DeRemer)", chapter: "lr", level: 2),
            .init(years: 1973...1973, name: "Pratt", chapter: "pratt", level: -1),
            .init(years: 1975...1975, name: "yacc", chapter: "lr", level: 1),
            .init(years: 1984...1984, name: "GLR (Tomita)", chapter: "generalizados", level: -1),
            .init(years: 2002...2004, name: "packrat, PEG (Ford)", chapter: "peg", level: 1),
            .init(years: 2010...2010, name: "GLL", chapter: "generalizados", level: -1),
            .init(years: 2011...2014, name: "LL(*), ALL(*)", chapter: "ll1", level: 2),
            .init(years: 2018...2018, name: "tree-sitter", chapter: "producao", level: -2),
            .init(years: 2020...2020, name: app.t("CPython moves to PEG", "CPython adota PEG"), chapter: "peg", level: 3),
            .init(years: 2024...2024, name: app.t("Ruby moves to Prism", "Ruby adota Prism"), chapter: "pratt", level: -3),
        ]
    }

    private static let span: ClosedRange<CGFloat> = 1957...2027

    var body: some View {
        if room < 700 { list } else { axis }
    }

    private func open(_ milestone: Milestone) {
        if let url = URL(string: "parsers://chapter/\(milestone.chapter)") { openURL(url) }
    }

    private func title(_ milestone: Milestone) -> String {
        app.guide.chapter(id: milestone.chapter)?.title ?? milestone.chapter
    }

    // MARK: - Wide: the line to scale

    private var axis: some View {
        FillWidth(limit: 1100 * scale) { width in
            let middle = 106 * scale
            let x = { (year: CGFloat) in (year - Self.span.lowerBound) / (Self.span.upperBound - Self.span.lowerBound) * width }
            ZStack(alignment: .topLeading) {
                Rectangle().fill(Theme.figureLine).frame(width: width, height: 1.6).offset(y: middle)
                ForEach(Array(stride(from: 1960, through: 2020, by: 10)), id: \.self) { year in
                    // Above or below, where no wire passes.
                    let above = year == 1970 || year == 2020
                    Rectangle().fill(Theme.figureLine).frame(width: 1.4, height: 10 * scale).position(x: x(CGFloat(year)), y: middle)
                    Text(String(year))
                        .font(.system(size: 10 * scale, design: .monospaced))
                        .foregroundStyle(Theme.secondary)
                        .fixedSize()
                        .position(x: x(CGFloat(year)), y: middle + (above ? -13 : 13) * scale)
                }
                ForEach(Array(milestones.enumerated()), id: \.offset) { i, milestone in
                    let y = middle + CGFloat(milestone.level) * 31 * scale + (milestone.level > 0 ? 8 : 0) * scale
                    Rectangle()
                        .fill(hovered == i ? Theme.link : Theme.edge)
                        .frame(width: 1.4, height: abs(y - middle))
                        .position(x: x(milestone.middle), y: (y + middle) / 2)
                    Capsule()
                        .fill(Theme.link)
                        .frame(width: max(x(CGFloat(milestone.years.upperBound)) - x(CGFloat(milestone.years.lowerBound)), 0) + 10 * scale, height: 10 * scale)
                        .position(x: x(milestone.middle), y: middle)
                }
                ForEach(Array(milestones.enumerated()), id: \.offset) { i, milestone in
                    let y = middle + CGFloat(milestone.level) * 31 * scale + (milestone.level > 0 ? 8 : 0) * scale
                    chip(milestone, i)
                        .modifier(KeptInside(center: x(milestone.middle), width: width))
                        .offset(y: y - 11 * scale)
                }
            }
            .frame(width: width, height: 220 * scale, alignment: .topLeading)
        }
    }

    private func chip(_ milestone: Milestone, _ i: Int) -> some View {
        Button { open(milestone) } label: {
            HStack(spacing: 5) {
                Text(milestone.when).foregroundStyle(Theme.secondary)
                Text(milestone.name).foregroundStyle(hovered == i ? Theme.link : Theme.text)
            }
            .font(.system(size: 11 * scale, weight: .medium))
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 7)
            .frame(height: 22 * scale)
            .background(Theme.node, in: Capsule())
            .overlay(Capsule().strokeBorder(hovered == i ? Theme.link : Theme.edge))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 ? i : hovered == i ? nil : hovered }
        .help(title(milestone))
        .accessibilityLabel("\(milestone.when), \(milestone.name)")
        .accessibilityHint(app.t("Opens the chapter \(title(milestone))", "Abre o capítulo \(title(milestone))"))
    }

    // MARK: - Narrow: the upright line

    /// The extra space after a milestone grows with the years until the next: the concentration
    /// between 1965 and 1975 shows here too.
    private func gap(after i: Int) -> CGFloat {
        guard i + 1 < milestones.count else { return 0 }
        return CGFloat(max(milestones[i + 1].years.lowerBound - milestones[i].years.lowerBound - 1, 0)) * 2.4
    }

    private var list: some View {
        let row = 38 * scale
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(milestones.enumerated()), id: \.offset) { i, milestone in
                Button { open(milestone) } label: {
                    HStack(alignment: .top, spacing: 10) {
                        Text(milestone.when)
                            .font(.system(size: 11 * scale, design: .monospaced))
                            .foregroundStyle(Theme.secondary)
                            .frame(width: 62 * scale, height: row, alignment: .trailing)
                        ZStack(alignment: .top) {
                            Rectangle().fill(Theme.figureLine).frame(width: 1.6)
                                .padding(.top, i == 0 ? row / 2 : 0)
                                .frame(maxHeight: i == milestones.count - 1 ? row / 2 : .infinity, alignment: .top)
                            Circle().fill(Theme.link).frame(width: 10 * scale, height: 10 * scale).padding(.top, row / 2 - 5 * scale)
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            Text(milestone.name).font(.system(size: 13 * scale, weight: .medium)).foregroundStyle(Theme.text)
                            Text(title(milestone)).font(.system(size: 11 * scale)).foregroundStyle(Theme.link)
                        }
                        .frame(height: row)
                        Spacer(minLength: 0)
                    }
                    .frame(height: row + gap(after: i) * scale, alignment: .top)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(milestone.when), \(milestone.name)")
                .accessibilityHint(app.t("Opens the chapter \(title(milestone))", "Abre o capítulo \(title(milestone))"))
            }
        }
    }
}

/// Centers the piece on a point without letting it go past the edges.
private struct KeptInside: ViewModifier {
    @State private var own: CGFloat = 0
    let center: CGFloat
    let width: CGFloat

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { own = $0 }
            .offset(x: min(max(center - own / 2, 0), width - own))
    }
}
