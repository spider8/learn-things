import SQLCore
import LearnCore
import LearnUI
import SwiftUI

struct NavItem: Identifiable, Hashable {
    let route: Route
    let title: String
    let symbol: String
    var id: Route { route }
}

struct NavSection: Identifiable {
    let title: String
    let color: Color
    let items: [NavItem]
    /// The first screen, which doesn't change with the language: by title, switching languages
    /// rebuilt the whole list, and the `NSOutlineView` crashed.
    var id: Route? { items.first?.route }
}

/// What the sidebar lists: the eight parts of the guide, the exercises and the lab.
struct Catalog {
    /// Family colors from the prototype: Fundamentals, Queries, Internals, Lab.
    static let fundamentals = Color.adaptive(dark: 0xF5A04A, light: 0xA85A00, darkHC: 0xFFB866, lightHC: 0x7A4000)
    static let queries = Color.adaptive(dark: 0x4CC9C0, light: 0x0B7A6E, darkHC: 0x7DE0D8, lightHC: 0x075A51)
    static let internals = Color.adaptive(dark: 0xBF8CF5, light: 0x7B3FC4, darkHC: 0xD4B0FF, lightHC: 0x5B2A99)
    static let lab = Color.adaptive(dark: 0x4A9CF5, light: 0x1F5FBF, darkHC: 0x8AC0FF, lightHC: 0x124591)
    static let exercises = Theme.pass

    let parts: [NavSection]
    let tools: NavSection
    /// Chapters and tools in reading order, for "Chapter 3 · 3 of 33" and ⌘← ⌘→.
    let sequence: [Route]

    init(guide: Guide, language: AppLanguage = .en) {
        parts = guide.parts.enumerated().map { index, part in
            NavSection(
                title: part.title,
                color: Self.color(ofPart: index),
                items: guide.chapters(inPart: index).map {
                    NavItem(route: .chapter($0.id), title: $0.title, symbol: "\($0.num).circle")
                }
            )
        }
        tools = NavSection(title: language.t("Lab", "Laboratório"), color: Self.lab, items: [
            NavItem(route: .editor, title: language.t("Query editor", "Editor de consultas"), symbol: "terminal"),
            NavItem(route: .plan, title: language.t("Execution plan", "Plano de execução"), symbol: "point.3.connected.trianglepath.dotted"),
            NavItem(route: .concurrency, title: language.t("Concurrency lab", "Lab de concorrência"), symbol: "arrow.triangle.branch"),
            NavItem(route: .schema, title: language.t("Store schema", "Esquema da loja"), symbol: "tablecells"),
        ])
        sequence = guide.ordered.map { .chapter($0.id) } + [.plan, .concurrency]
    }

    /// I Fundamentals and III Modeling are the base; II is querying; IV to VI, the engine's
    /// internals; VII and VIII, operations, in the lab's color.
    static func color(ofPart index: Int) -> Color {
        switch index {
        case 0, 2: fundamentals
        case 1: queries
        case 3, 4, 5: internals
        default: lab
        }
    }

    func item(for route: Route) -> (section: NavSection, item: NavItem)? {
        for section in parts + [tools] {
            if let item = section.items.first(where: { $0.route == route }) { return (section, item) }
        }
        return nil
    }

    func color(for route: Route) -> Color {
        if case .exercise = route { return Self.exercises }
        return item(for: route)?.section.color ?? Theme.link
    }

    /// "15 of 33": a chapter's position among the chapters. The lab screens are part of the reading
    /// sequence (⌘→ goes through them), but they aren't chapters and get no number.
    func position(of route: Route) -> (index: Int, count: Int)? {
        let chapters = sequence.filter { if case .chapter = $0 { true } else { false } }
        return chapters.firstIndex(of: route).map { ($0 + 1, chapters.count) }
    }
}
