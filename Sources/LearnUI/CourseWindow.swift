import LearnCore
import SwiftUI

extension EnvironmentValues {
    /// The course open in the window, for what is the same in all of them.
    @Entry var courseHost: (any CourseHost)?
}

/// What each course, and Welcome, draws in the app window.
public enum CoursePart {
    case sidebar, screen, inspector
    /// The toolbar path, with the width that the window's and the screen's buttons leave for it.
    case path(width: CGFloat)
}

/// The app window: the sidebar, the screen, the panel and the toolbar. There is only one, and
/// switching courses swaps the contents of the columns. With one split view per course, AppKit lost
/// the divider of one of them when the next switch started before the new split view was in the
/// window, and the app crashed.
public struct CourseWindow: View {
    @Environment(\.appLanguage) private var language
    @AppStorage(SettingsKey.showInspector) private var showInspector = true
    @State private var pathWidth: CGFloat = 900
    /// The panel's width when it closed. Reopened inside an AppKit animation, as in a switch from
    /// the Course menu, it comes at the ideal width, not the one the learner gave it.
    @State private var panelWidth: CGFloat?
    @AppStorage(SettingsKey.inspectorWidth) private var savedPanelWidth = Double(Theme.inspectorIdeal)
    @State private var now = Now()
    private let host: (any CourseHost)?
    private let home: (CoursePart) -> AnyView

    /// With no open course, `home` draws the parts. Welcome has no panel.
    public init(_ host: (any CourseHost)?, home: @escaping (CoursePart) -> AnyView = { _ in AnyView(EmptyView()) }) {
        self.host = host
        self.home = home
    }

    public var body: some View {
        now.hasInspector = hasInspector
        let opening = now.openingWidth ?? min(max(savedPanelWidth, Theme.inspectorMin), Theme.inspectorMax)
        now.openingWidth = opening
        return NavigationSplitView {
            // The width goes on the column's root: applied only to the list, inside the stack, it
            // was ignored, and on a first launch the sidebar came out narrow, with names cut off.
            view(.sidebar)
                .navigationSplitViewColumnWidth(min: Theme.sidebarMin, ideal: Theme.sidebarIdeal, max: Theme.sidebarMax)
        } detail: {
            view(.screen)
                .frame(minWidth: 460, maxWidth: .infinity, maxHeight: .infinity)
                .measuresPane()
                // In 20 pt steps, so the toolbar doesn't measure the path again at every point.
                // With the sidebar closed, the window's buttons and its own take up the start of
                // the toolbar.
                .onGeometryChange(for: CGFloat.self) {
                    (($0.size.width - max(0, 130 - $0.frame(in: .global).minX)) / 20).rounded(.down) * 20
                } action: { pathWidth = $0 }
        }
        // Applied to the split view, not to the detail, the panel becomes a full-height column in
        // native Liquid Glass, with its part of the toolbar on top.
        .inspector(isPresented: inspector) {
            view(.inspector)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { [now] in
                    guard now.hasInspector, $0 >= Theme.inspectorMin, $0 != now.panelWidth else { return }
                    now.panelWidth = $0
                    // Once, when the drag stops, and not at every point of it.
                    now.saving?.cancel()
                    now.saving = Task {
                        try await Task.sleep(for: .milliseconds(300))
                        if let width = now.panelWidth { savedPanelWidth = width }
                    }
                }
                .inspectorColumnWidth(min: Theme.inspectorMin, ideal: panelWidth ?? opening, max: Theme.inspectorMax)
                .toolbar {
                    if hasInspector {
                        ToolbarSpacer(.flexible)
                        ToolbarItem(placement: .primaryAction) { InspectorToggle(isPresented: $showInspector, language: language) }
                    }
                }
        }
        .responsiveInspector(isPresented: $showInspector)
        // Only on close: changing the ideal width mid-drag would fight the pointer.
        .onChange(of: showInspector && hasInspector) { if !$1 { panelWidth = now.panelWidth } }
        // Switching courses is not opening or closing the panel: with no animation, it is already
        // in place when the new screen appears.
        .transaction(value: host?.course) {
            $0.animation = nil
            $0.disablesAnimations = true
        }
        // No `.toolbarBackgroundVisibility(.hidden)`: it also turns off the scroll edge effect, and
        // the text ran under the path in the toolbar.
        .toolbar {
            // The app's Back and Forward are history only; these move in sidebar order.
            StepToolbar(steps, language: language) { host?.open(step: $0) }
            ToolbarItem(placement: .navigation) { view(.path(width: pathWidth - windowButtons)) }
                .sharedBackgroundVisibility(.hidden)
        }
    }

    private func view(_ part: CoursePart) -> some View {
        (host?.view(of: part) ?? home(part))
            .id(host?.course)
            .environment(\.courseHost, host)
    }

    private var steps: CourseSteps? {
        host.flatMap { CourseSteps($0.path, at: $0.location) }
    }

    /// What the window and the app put in the toolbar: Back and Forward, Previous and Next, the
    /// bookmark and, with the panel closed, the button that opens it. Measured in the toolbar,
    /// spacing included; Forward counts even when it isn't there.
    private var windowButtons: CGFloat {
        132 + (steps == nil ? 0 : 76) + (hasInspector && !showInspector ? 52 : 0)
    }

    /// A course that didn't open has no panel either.
    private var hasInspector: Bool { host?.location != nil }

    /// A screen with no panel hides it, but doesn't change the learner's choice, which holds for
    /// the next course. SwiftUI reports that the panel closed through the `Binding` from before the
    /// switch: that's why it asks what the window is like now.
    private var inspector: Binding<Bool> {
        Binding { [now] in showInspector && now.hasInspector } set: { [now] in if now.hasInspector { showInspector = $0 } }
    }

    private final class Now {
        var hasInspector = false
        var panelWidth: CGFloat?
        /// The width the app opened with, the same until the panel closes.
        var openingWidth: CGFloat?
        var saving: Task<Void, any Error>?
    }
}
