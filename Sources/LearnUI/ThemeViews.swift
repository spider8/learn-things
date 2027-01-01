import LearnCore
import SwiftUI

public extension View {
    /// Content card: veil and hairline border, no glass (glass is for the control layer).
    func card(radius: CGFloat = Theme.cardRadius, fill: Color = Theme.fill) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(fill, in: shape).overlay(shape.strokeBorder(Theme.hairline))
    }

    /// Animation that respects "Reduce Motion" in System Settings.
    func motionSafeAnimation<V: Equatable>(_ animation: Animation?, value: V) -> some View {
        modifier(MotionSafeAnimation(animation: animation, value: value))
    }

    /// Subtle visual cue on the right edge of a horizontal scroll, while there is more that way.
    func horizontalScrollCue(width: CGFloat = 18) -> some View { modifier(HorizontalScrollCue(width: width)) }

    /// Fades the left or right edge of a horizontal scroll while there is more code that way: a
    /// line cut off right at the edge looked like it ended there. Goes before the box background.
    func horizontalScrollFade() -> some View { modifier(HorizontalScrollFade()) }

    /// Fades the top or bottom edge of a vertical scroll while there is more text that way: a
    /// statement cut off right at a line looked like it ended there.
    func verticalScrollFade() -> some View { modifier(VerticalScrollFade()) }

    /// The label of a borderless button with a click area of at least 24×24 pt.
    func clickTarget() -> some View {
        frame(minWidth: 24, minHeight: 24).contentShape(Rectangle())
    }

    /// Closes the right panel when the window shrinks below `threshold` and reopens it when it fits
    /// again: the app stays usable in Split View (half of a MacBook screen).
    func responsiveInspector(isPresented: Binding<Bool>, threshold: CGFloat = 1040) -> some View {
        modifier(ResponsiveInspector(isPresented: isPresented, threshold: threshold))
    }
}

private struct VerticalScrollFade: ViewModifier {
    private struct Edges: Equatable { var top = false, bottom = false }
    @State private var hidden = Edges()

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Edges.self) { scroll in
                Edges(top: scroll.visibleRect.minY > 2, bottom: scroll.visibleRect.maxY < scroll.contentSize.height - 2)
            } action: { hidden = $1 }
            .mask {
                VStack(spacing: 0) {
                    edge(hidden.top, from: .top)
                    Color.black
                    edge(hidden.bottom, from: .bottom)
                }
            }
    }

    private func edge(_ fades: Bool, from start: UnitPoint) -> some View {
        LinearGradient(colors: [.black.opacity(fades ? 0.1 : 1), .black], startPoint: start, endPoint: start == .top ? .bottom : .top)
            .frame(height: 22)
    }
}

private struct HorizontalScrollCue: ViewModifier {
    let width: CGFloat
    /// Also applies to a `Color.clear` on top of an AppKit scroll view, which doesn't say where it is.
    @State private var hidesMore = true

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { $0.visibleRect.maxX < $0.contentSize.width - 2 } action: { hidesMore = $1 }
            .overlay(alignment: .trailing) {
                LinearGradient(colors: [.clear, Color.primary.opacity(0.08)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: width)
                    .opacity(hidesMore ? 1 : 0)
                    .allowsHitTesting(false)
            }
    }
}

private struct HorizontalScrollFade: ViewModifier {
    private struct Edges: Equatable { var left = false, right = false }
    @State private var hidden = Edges()

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Edges.self) { scroll in
                Edges(left: scroll.visibleRect.minX > 2, right: scroll.visibleRect.maxX < scroll.contentSize.width - 2)
            } action: { hidden = $1 }
            .mask {
                HStack(spacing: 0) {
                    edge(hidden.left, from: .leading)
                    Color.black
                    edge(hidden.right, from: .trailing)
                }
            }
    }

    private func edge(_ fades: Bool, from start: UnitPoint) -> some View {
        LinearGradient(colors: [.black.opacity(fades ? 0.1 : 1), .black], startPoint: start, endPoint: start == .leading ? .trailing : .leading)
            .frame(width: 32)
    }
}

private struct ResponsiveInspector: ViewModifier {
    @Binding var isPresented: Bool
    let threshold: CGFloat
    /// The app closed the panel for lack of space, not the learner. Persisted: it holds across a
    /// course switch and for someone who quits the app with the window narrow.
    @AppStorage(SettingsKey.inspectorClosedForWidth) private var closedForWidth = false

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width in
                guard width > 0 else { return }
                if width < threshold {
                    guard isPresented else { return }
                    isPresented = false
                    closedForWidth = true
                } else if closedForWidth {
                    closedForWidth = false
                    isPresented = true
                }
            }
            // Whoever opens it in a narrow window is in charge of it again.
            .onChange(of: isPresented) { if isPresented { closedForWidth = false } }
    }
}

/// The right panel's button, the same in every course: `sidebar.right`, tinted with the accent
/// while the panel is open, as in the reference app.
public struct InspectorToggle: View {
    @Binding var isPresented: Bool
    let language: AppLanguage

    public init(isPresented: Binding<Bool>, language: AppLanguage) {
        _isPresented = isPresented
        self.language = language
    }

    public var body: some View {
        let label = isPresented
            ? language.t("Hide Inspector", "Esconder o painel")
            : language.t("Show Inspector", "Mostrar o painel")
        Button { isPresented.toggle() } label: {
            Label(label, systemImage: "sidebar.right")
                .foregroundStyle(isPresented ? Color.accentColor : .primary)
        }
        .labelStyle(.iconOnly)
        .help("\(label) (⌥⌘0)")
    }
}

private struct MotionSafeAnimation<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let animation: Animation?
    let value: V

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}

/// Progress bar that draws no colored tip at 0% and has a legible track in both themes. Beside a
/// text with the count, hide it from VoiceOver, which would say just "40%", of nothing.
public struct ZeroSafeProgressBar: View {
    let value: Double
    let total: Double
    let tint: Color
    let height: CGFloat

    public init(value: Double, total: Double = 1, tint: Color = Theme.pass, height: CGFloat = 5) {
        self.value = value
        self.total = total
        self.tint = tint
        self.height = height
    }

    private var fraction: Double {
        guard total > 0 else { return 0 }
        return min(max(value / total, 0), 1)
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.progressTrack)
                if fraction > 0 {
                    Capsule()
                        .fill(tint)
                        .frame(width: max(height, geo.size.width * fraction))
                }
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityValue("\(Int((fraction * 100).rounded()))%")
    }
}

/// All-caps monospace label with `textScale` support.
public struct LabelText: View {
    @Environment(\.textScale) private var scale
    let text: String
    let color: Color
    let lines: Int
    let tracking: CGFloat

    public init(_ text: String, color: Color = Theme.secondary, lines: Int = 1, tracking: CGFloat = Theme.sectionTracking) {
        self.text = text
        self.color = color
        self.lines = lines
        self.tracking = tracking
    }

    public var body: some View {
        Text(text)
            .textCase(.uppercase)
            .font(Theme.label(10, scale: scale))
            .tracking(tracking)
            .foregroundStyle(color)
            .lineLimit(lines)
    }
}

/// Floating action bar: glass buttons in a single container, so the glass merges when they are
/// close.
public struct ActionBar<Content: View>: View {
    let spacing: CGFloat
    let content: Content

    public init(spacing: CGFloat = 8, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        GlassEffectContainer(spacing: spacing) {
            HStack(spacing: spacing) { content }
        }
    }
}

/// Shortcut shown next to a button's label.
public struct KeyHint: View {
    let keys: String

    public init(keys: String) { self.keys = keys }

    public var body: some View {
        Text(keys)
            .font(.subheadline)
            .opacity(0.85)
    }
}
