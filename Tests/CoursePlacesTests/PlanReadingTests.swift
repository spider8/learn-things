import SQLCore
import Testing
@testable import SQLUI

/// 18 estimated rows and 17.6 read per execution both show as 18: the text can't point to that node
/// as the one that missed the most.
@Test func roundedEstimatesCountAsRight() throws {
    func reading(_ estimate: Double, _ actual: Double, loops: Int = 1) throws -> String {
        let plan = try #require(Plan(json: """
        [{"Plan": {"Node Type": "Seq Scan", "Relation Name": "t", "Alias": "t", "Startup Cost": 0, "Total Cost": 9, "Plan Rows": \(estimate),
          "Plan Width": 4, "Actual Startup Time": 0.1, "Actual Total Time": 0.2, "Actual Rows": \(actual), "Actual Loops": \(loops)}, "Execution Time": 0.3}]
        """))
        return PlanReading.html(plan, language: .pt)
    }
    #expect(try reading(18, 17.6, loops: 100).contains("Fora o arredondamento, todas as estimativas bateram"))
    #expect(try reading(18, 18).contains("Todas as estimativas bateram"))
    #expect(try reading(20, 18).contains("no nó em que mais errou"))
}
