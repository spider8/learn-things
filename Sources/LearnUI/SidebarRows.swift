import LearnCore
import SwiftUI

/// Color of an icon or badge in a sidebar row. On the selected row it turns white: over the
/// selection blue the app's colors disappear, even more with "Increase contrast".
private struct RowTint: ViewModifier {
    @Environment(\.backgroundProminence) private var prominence
    let color: Color

    func body(content: Content) -> some View {
        content.foregroundStyle(prominence == .increased ? AnyShapeStyle(.white) : AnyShapeStyle(color))
    }
}

/// White on the selected row, and the system color off it. The system already does this, except in
/// dark mode with "Increase contrast", where it leaves text and icon in a faded light blue over the
/// selection blue. A `Label`'s icon doesn't inherit the label's style: it takes its own.
private struct WhiteWhenSelected: ViewModifier {
    @Environment(\.backgroundProminence) private var prominence

    func body(content: Content) -> some View {
        if prominence == .increased {
            content.foregroundStyle(.white)
        } else {
            content
        }
    }
}

public extension View {
    func rowTint(_ color: Color) -> some View { modifier(RowTint(color: color)) }
    func whiteWhenSelected() -> some View { modifier(WhiteWhenSelected()) }
}

/// A sidebar row that is just a title and a symbol (Overview, the tools).
public struct SidebarLabel: View {
    let title: String
    let symbol: String

    public init(title: String, symbol: String) {
        self.title = title
        self.symbol = symbol
    }

    public var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: symbol).whiteWhenSelected()
        }
        .whiteWhenSelected()
    }
}

/// A titled sidebar group. The gray the system gives a `Section("…")` title comes to 2.2:1 on the
/// light background.
public struct SidebarGroup<Content: View>: View {
    private let title: String
    private let content: Content

    public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public var body: some View {
        Section { content } header: { Text(title).foregroundStyle(Theme.secondary) }
    }
}

/// The sidebar footer: how much of the course has been done. Right-clicking it resets progress, in
/// every course.
public struct SidebarProgress<Lines: View>: View {
    @Environment(\.appLanguage) private var language
    @Environment(\.courseHost) private var host
    private let lines: Lines

    /// A course that shows more than one tally stacks them here.
    public init(@ViewBuilder lines: () -> Lines) {
        self.lines = lines()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) { lines }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .contextMenu {
                Button(language.t("Reset Progress…", "Zerar o progresso…"), systemImage: "arrow.counterclockwise", role: .destructive) {
                    host?.requestReset()
                }
            }
    }
}

public extension SidebarProgress where Lines == SidebarProgressLine {
    /// `summary` is what each course counts ("3 of 10 pieces", "42 %"), to the right of the title
    /// and read by VoiceOver.
    init(value: Double, total: Double = 1, summary: String) {
        self.init { SidebarProgressLine(value: value, total: total, summary: summary) }
    }
}

/// A `SidebarProgress` tally. Without a title, it is "Progresso".
public struct SidebarProgressLine: View {
    @Environment(\.appLanguage) private var language
    let title: String?
    let value: Double
    let total: Double
    let summary: String

    public init(_ title: String? = nil, value: Double, total: Double = 1, summary: String) {
        self.title = title
        self.value = value
        self.total = total
        self.summary = summary
    }

    public var body: some View {
        let title = title ?? language.t("Progress", "Progresso")
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(title).lineLimit(1)
                Spacer(minLength: 8)
                Text(summary).monospacedDigit()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.secondary)
            ZeroSafeProgressBar(value: value, total: total, tint: Theme.pass)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
    }
}

public extension View {
    /// An exercise's row, with its state spoken by VoiceOver: on a `Label` icon in a list, it
    /// doesn't read any label.
    func exerciseState(solved: Bool, passed: Int, total: Int, in lang: AppLanguage) -> some View {
        accessibilityElement(children: .combine)
            .accessibilityValue(solved ? lang.t("solved", "resolvido")
                                : passed > 0 ? lang.t("in progress (\(passed) of \(total))", "em andamento (\(passed) de \(total))")
                                : lang.t("not done", "não feito"))
    }
}

/// Scrolls the sidebar `List` to the active route's item on open and on every route change,
/// respecting "Reduce Motion". On open the item appears already centered; after that, the list only
/// moves as far as needed for it to show: centering the just-clicked row pulled the next one out
/// from under the pointer, and a click made during the scroll was lost.
public struct SidebarAutoScroll<Route: Hashable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var opened = false
    let proxy: ScrollViewProxy
    let route: Route

    public init(proxy: ScrollViewProxy, route: Route) {
        self.proxy = proxy
        self.route = route
    }

    public func body(content: Content) -> some View {
        content
            // On the first layout, before the first draw: in a `.task`, switching courses showed
            // the list at the top.
            .onGeometryChange(for: Bool.self) { $0.size.height > 0 } action: { if $0, !opened { proxy.scrollTo(route, anchor: .center) } }
            .task(id: route) {
                try? await Task.sleep(for: .milliseconds(80))
                guard !Task.isCancelled else { return }
                if opened { scroll() }
                // A List estimates the height of rows it hasn't drawn yet: in a long sidebar, like
                // SQL's, the first scrollTo stops short of an item near the end. The second, with
                // the rows already measured, gets it right.
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                scroll()
                opened = true
            }
    }

    private func scroll() {
        withAnimation(reduceMotion || !opened ? nil : .easeInOut(duration: 0.2)) { proxy.scrollTo(route) }
    }
}

public extension View {
    func sidebarAutoScroll<Route: Hashable>(proxy: ScrollViewProxy, route: Route) -> some View {
        modifier(SidebarAutoScroll(proxy: proxy, route: route))
    }
}
