import Testing
@testable import SQLUI

/// A pilha preguiçosa só estima a altura do que nunca foi desenhado: o salto a uma seção rola de novo até o
/// título estar no topo, e outra vez se algo crescer acima dele.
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
