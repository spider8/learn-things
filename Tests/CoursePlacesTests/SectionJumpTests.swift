import Testing
@testable import SQLUI

/// A click in the panel while the screen is still returning to the reading position: the line over
/// there measures once more, at the top.
@MainActor @Test func theRowOfTheLastJumpDoesNotEndTheNext() async throws {
    let jump = SectionJump()
    jump.start("c13-3") { jump.measure("c13-3", 0) } done: {}
    try await Task.sleep(for: .milliseconds(100))
    var scrolls = 0, ended = false
    jump.start("c13-e5") {
        scrolls += 1
        if scrolls == 3 { jump.measure("c13-e5", 0) }
    } done: { ended = true }
    jump.measure("c13-3", 0)
    for _ in 0..<100 where !ended { try await Task.sleep(for: .milliseconds(50)) }
    #expect(ended && scrolls == 3 && jump.y == 0)
}

/// The lazy stack only estimates the height of what was never drawn: a jump to a section scrolls
/// again until the heading is at the top, and once more if something grows above it.
@MainActor @Test func theJumpEndsWithTheTitleAtTheTop() async throws {
    let jump = SectionJump()
    var scrolls = 0, ended = false
    jump.start("c05-7") {
        scrolls += 1
        jump.y = scrolls < 4 ? 900 : 0
        if scrolls == 4 {
            Task { try? await Task.sleep(for: .milliseconds(200)); jump.y = 300 }
        }
    } done: { ended = true }
    #expect(jump.target == "c05-7")
    for _ in 0..<100 where !ended { try await Task.sleep(for: .milliseconds(50)) }
    #expect(ended && scrolls == 5 && jump.y == 0 && jump.target == nil)
}
