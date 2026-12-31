import LearnCore
import SwiftUI

public extension View {
    /// On a `ScrollView` with a chapter: reopens where the learner stopped, stays on the same row
    /// when the window or the text size change (the rows are `pageRow` and `pageSegment`) and
    /// reports when they reached the end having read the way there (`ReadingSpot`).
    ///
    /// `jump` is the id to scroll to (search, table of contents), only when the request is for this
    /// chapter: during a switch, the outgoing one still sees the incoming one's request. `jumped`
    /// clears it. `glides` scrolls with animation.
    func tracksReading(_ key: String, in places: ReadingPlaces, jump: (any Hashable & Sendable)?, glides: Bool = true,
                       jumped: @escaping () -> Void, finished: @escaping () -> Void) -> some View {
        modifier(ReadingTracker(key: key, places: places, jump: jump, glides: glides, jumped: jumped, finished: finished))
    }
}

private struct ReadingTracker: ViewModifier {
    @State private var position: ScrollPosition
    @State private var gliding = Gliding()
    /// The scroll the app asked for and that hasn't released the page yet.
    @State private var scrolling: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = PagePlace()
    @Environment(\.readingPlace) private var place
    @Environment(\.textScale) private var scale
    @Environment(\.appLanguage) private var language
    let key: String
    let places: ReadingPlaces
    let jump: (any Hashable & Sendable)?
    let glides: Bool
    let jumped: () -> Void
    let finished: () -> Void

    /// An animated scroll to another section passes over text without anyone reading it. A class
    /// with no observation: changing phase doesn't redraw the chapter.
    @MainActor
    private final class Gliding {
        var isOn = false
        /// The learner scrolled after the last jump: the page no longer belongs to the app.
        var isOver = false
        /// The app is still taking the page somewhere: what is at the top isn't where the reading is.
        var isJumping = true
        var viewport: Viewport?
    }

    private struct Viewport: Equatable {
        var top: CGFloat
        var height: CGFloat
        var content: CGFloat
    }

    init(key: String, places: ReadingPlaces, jump: (any Hashable & Sendable)?, glides: Bool,
         jumped: @escaping () -> Void, finished: @escaping () -> Void) {
        self.key = key
        self.places = places
        self.jump = jump
        self.glides = glides
        self.jumped = jumped
        self.finished = finished
        let start = jump == nil ? places[key].offset : 0
        _position = State(initialValue: start > 0 ? ScrollPosition(y: start) : ScrollPosition())
    }

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: Viewport.self) {
                Viewport(top: $0.contentOffset.y + $0.contentInsets.top,
                         height: $0.containerSize.height - $0.contentInsets.top - $0.contentInsets.bottom,
                         content: $0.contentSize.height)
            } action: { _, now in
                gliding.viewport = now
                if !gliding.isOn { see(now) }
            }
            .onScrollPhaseChange { _, phase, context in
                gliding.isOn = phase == .animating
                if phase == .interacting {
                    gliding.isOver = true
                    page.release()
                }
                guard phase == .idle else { return }
                let g = context.geometry
                let now = Viewport(top: g.contentOffset.y + g.contentInsets.top,
                                   height: g.containerSize.height - g.contentInsets.top - g.contentInsets.bottom,
                                   content: g.contentSize.height)
                gliding.viewport = now
                see(now)
            }
            .environment(\.pagePlace, page)
            .onChange(of: scale) { page.resized() }
            // The page is the same in both languages, with different text: the rows have the same name.
            .onChange(of: language) { page.resized() }
            .onDisappear { page.stopWatching() }
            .onAppear {
                ReadingPlace.Open.shared.place = place
                let saved = jump == nil ? places[key].anchor : nil
                page.isJumping = { gliding.isJumping }
                page.anchored = { places[key].anchor = $0 }
                page.settled = {
                    guard let now = gliding.viewport, now.content > 0 else { return }
                    places[key].reflow(height: now.content)
                    see(now)
                }
                // A request made before the page existed waits for the text to be laid out.
                scrolling = Task {
                    try? await Task.sleep(for: .milliseconds(250))
                    guard !Task.isCancelled else { return }
                    if let jump {
                        scroll(to: jump, animation: nil)
                    } else {
                        land()
                        if let saved { page.resume(at: saved) }
                    }
                }
            }
            .onChange(of: jump.map { AnyHashable($0) }) {
                if let jump { scroll(to: jump, animation: glides && !reduceMotion ? .smooth : nil) }
            }
    }

    /// The app released the page: where it is, is where the reading is.
    private func land() {
        position = ScrollPosition()
        gliding.isJumping = false
        page.refresh()
    }

    private func scroll(to id: any Hashable & Sendable, animation: Animation?) {
        jumped()
        scrolling?.cancel()
        gliding.isOver = false
        gliding.isJumping = true
        page.release()
        withAnimation(animation) { position.scrollTo(id: id, anchor: .top) }
        // While the position holds the target, a relayout goes back to it if the scroll didn't come
        // from the trackpad (the editor's cursor, a screen reader).
        scrolling = Task {
            try? await Task.sleep(for: .milliseconds(animation == nil ? 100 : 700))
            // Releasing right after the animation isn't enough: the first scroll not from the
            // trackpad would redo it up to the target. An instant jump to the same place ends it.
            if animation != nil, !Task.isCancelled, !gliding.isOver {
                position.scrollTo(id: id, anchor: .top)
                try? await Task.sleep(for: .milliseconds(100))
            }
            if !Task.isCancelled { land() }
        }
    }

    private func see(_ now: Viewport) {
        // While the page is settling, nobody has read what goes by on screen.
        guard now.height > 0, now.content > 0, !page.isHolding else { return }
        let bottom = now.top + now.height
        var spot = places[key]
        spot.offset = now.top
        // The end is the footer starting to show, not its last line.
        let isRead = spot.see(now.top...max(bottom, now.top), height: now.content,
                              atEnd: bottom >= now.content - max(80, now.height * 0.25))
        places[key] = spot
        if isRead { finished() }
    }
}
