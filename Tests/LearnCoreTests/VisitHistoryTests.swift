import Testing
@testable import LearnCore

struct VisitHistoryTests {
    @Test func backCrossesCoursesAndPages() {
        var history = VisitHistory(start: "weak")
        history.visit("sql/c01")
        history.visit("shell/pipes")
        #expect(history.previous == "sql/c01")
        let steps = [history.goBack(), history.goBack(), history.goBack(), history.goForward()]
        #expect(steps == ["sql/c01", "weak", nil, "sql/c01"])
        #expect(history.next == "shell/pipes")
    }

    /// Opening the screen `goBack` asked for reports the change like any other.
    @Test func arrivingWhereBackPointedIsNotAVisit() {
        var history = VisitHistory(start: 1)
        history.visit(2)
        _ = history.goBack()
        history.visit(1)
        #expect(history.next == 2)
        #expect(history.previous == nil)
        history.visit(3)
        #expect(history.next == nil)
        #expect(history.previous == 1)
    }
}
