import Testing
import SQLCore

/// The subtitle of a node with no table or index uses the first detail; a number comes with its unit.
@Test func planSubtitleGivesBareNumbersAUnit() throws {
    let json = """
    [{"Plan": {"Node Type": "Hash Join", "Hash Cond": "(i.order_id = p.id)", "Plans": [
      {"Node Type": "Seq Scan", "Relation Name": "items", "Alias": "i"},
      {"Node Type": "Hash", "Hash Buckets": 1024, "Peak Memory Usage": 9, "Plans": [
        {"Node Type": "Gather", "Workers Launched": 2, "Plans": [
          {"Node Type": "Seq Scan", "Relation Name": "orders", "Alias": "p"}
        ]}
      ]}
    ]}}]
    """
    let plan = try #require(Plan(json: json))
    let subtitles = plan.root.flattened.map(\.node.subtitle)
    #expect(subtitles == ["(i.order_id = p.id)", "items i", "9 kB", "2 workers", "orders p"])
}

/// A node that stopped being read because of a Limit didn't misestimate; one below the Sort was
/// read to the end and counts. A Limit that didn't fill up cut nothing.
@Test func rowsCutByALimitAreNotAnEstimateError() throws {
    func plan(limitRows: Int, sortRows: Int) throws -> [String: Double?] {
        let json = """
        [{"Plan": {"Node Type": "Limit", "Plan Rows": 10, "Actual Rows": \(limitRows), "Actual Loops": 1, "Plans": [
          {"Node Type": "Sort", "Plan Rows": 300, "Actual Rows": \(sortRows), "Actual Loops": 1, "Plans": [
            {"Node Type": "Aggregate", "Strategy": "Hashed", "Plan Rows": 300, "Actual Rows": 17, "Actual Loops": 1}
          ]}
        ]}}]
        """
        let nodes = try #require(Plan(json: json)).root.flattened.map(\.node)
        return Dictionary(uniqueKeysWithValues: nodes.map { ($0.nodeType, $0.estimateError) })
    }
    let cut = try plan(limitRows: 10, sortRows: 10)
    #expect(cut["Sort"] == .some(nil))
    #expect(cut["Aggregate"] == 300.0 / 17)
    let whole = try plan(limitRows: 3, sortRows: 3)
    #expect(whole["Sort"] == 100)
}

/// Plans measured in PostgreSQL 18, with only the fields the app reads.
struct MeasuredPlanTests {
    private func nodes(_ json: String) throws -> [PlanNode] {
        try #require(Plan(json: json)).root.flattened.map(\.node)
    }

    /// `SELECT count(*) FROM order_items a JOIN order_items b ON a.product_id = b.product_id`: 600
    /// rows stored, and 10,977 read, because the Merge Join backs up at each repeated key.
    @Test func rowsReadAgainByAMergeJoinAreNotAnEstimateError() throws {
        let nodes = try nodes(Self.merge)
        let inner = try #require(nodes.first { $0.nodeType == "Materialize" })
        #expect(inner.rereadByMerge)
        #expect(inner.estimateError == nil)
        #expect(nodes.allSatisfy { !$0.estimateIsOff })
    }

    /// An inner side that yields less than estimated, and that nobody cut, is still an error.
    @Test func theInnerSideOfAMergeJoinCanStillBeWrong() throws {
        let json = """
        [{"Plan": {"Node Type": "Merge Join", "Join Type": "Full", "Plan Rows": 600, "Actual Rows": 600, "Actual Loops": 1, "Plans": [
          {"Node Type": "Sort", "Parent Relationship": "Outer", "Plan Rows": 600, "Actual Rows": 600, "Actual Loops": 1},
          {"Node Type": "Sort", "Parent Relationship": "Inner", "Plan Rows": 600, "Actual Rows": 3, "Actual Loops": 1}
        ]}}]
        """
        #expect(try nodes(json)[2].estimateError == 200)
    }

    /// In a semi-join, each customer's search stops at the first order: 9 estimated, 0.9 on average.
    @Test func aSemiJoinStopsAtTheFirstMatch() throws {
        let nodes = try nodes(Self.semi)
        #expect(nodes.last?.mayStopEarly == true)
        #expect(nodes.last?.estimateError == nil)
    }

    @Test func existsReadsOneRow() throws {
        #expect(try nodes(Self.exists).last?.estimateError == nil)
    }

    @Test func aBitmapAndHasNoRowCount() throws {
        let nodes = try nodes(Self.bitmapAnd)
        #expect(nodes[1].nodeType == "BitmapAnd")
        #expect(nodes[1].estimateError == nil)
        #expect(nodes[2].estimateError == 9027.0 / 9000)
    }

    /// With an empty Hash, the Hash Join reads one row from the other side and stops.
    @Test func anEmptyHashEndsTheJoin() throws {
        let nodes = try nodes(Self.emptyHash)
        #expect(nodes[1].actualRows == 1)
        #expect(nodes[1].estimateError == nil)
        #expect(nodes[3].estimateError == 1)
    }

    @Test func onlyTheDisabledNodeSaysSo() throws {
        #expect(try nodes(Self.disabled).filter(\.disabled).map(\.nodeType) == ["Nested Loop"])
    }

    /// The estimate applies to one execution: 1 row per loop is a correct estimate, not 240 against 27.
    @Test func theErrorIsMeasuredPerExecution() throws {
        let probe = try #require(try nodes(Self.disabled).first { $0.nodeType == "Memoize" })
        #expect(probe.loops == 240)
        #expect(probe.estimateError == 1)
    }

    /// EXPLAIN hangs the CTE on the top node with its time already inside the CTE Scan: the CTE's
    /// time isn't the node's.
    @Test func aCTEIsNotChargedToItsReader() throws {
        let nodes = try nodes(Self.cte)
        let own = try #require(nodes[0].exclusiveTime)
        #expect(nodes[0].nodeType == "CTE Scan")
        #expect(own < 0.01)
        let sum = nodes.compactMap(\.exclusiveTime).reduce(0, +)
        #expect(abs(sum - nodes[0].actualTime!) < 0.1)
    }

    @Test func aNodeThatNeverRanHasNoError() throws {
        let json = """
        [{"Plan": {"Node Type": "Nested Loop", "Join Type": "Inner", "Plan Rows": 50, "Actual Rows": 0, "Actual Loops": 1, "Plans": [
          {"Node Type": "Seq Scan", "Parent Relationship": "Outer", "Plan Rows": 1, "Actual Rows": 0, "Actual Loops": 1},
          {"Node Type": "Index Scan", "Parent Relationship": "Inner", "Plan Rows": 50, "Actual Rows": 0, "Actual Loops": 0}
        ]}}]
        """
        let nodes = try nodes(json)
        #expect(nodes[2].neverExecuted)
        #expect(nodes[2].estimateError == nil)
        #expect(nodes[0].estimateError == 50)
    }

    private static let merge = """
    [{"Plan": {"Node Type": "Aggregate", "Strategy": "Plain", "Plan Rows": 1, "Actual Rows": 1.0, "Actual Loops": 1, "Actual Total Time": 1.411, "Plans": [
        {"Node Type": "Merge Join", "Parent Relationship": "Outer", "Join Type": "Inner", "Plan Rows": 10992, "Actual Rows": 10992.0, "Actual Loops": 1, "Actual Total Time": 1.162, "Inner Unique": false, "Plans": [
          {"Node Type": "Index Only Scan", "Parent Relationship": "Outer", "Plan Rows": 600, "Actual Rows": 600.0, "Actual Loops": 1, "Actual Total Time": 0.383},
          {"Node Type": "Materialize", "Parent Relationship": "Inner", "Plan Rows": 600, "Actual Rows": 10977.0, "Actual Loops": 1, "Actual Total Time": 0.286, "Plans": [
            {"Node Type": "Index Only Scan", "Parent Relationship": "Outer", "Plan Rows": 600, "Actual Rows": 600.0, "Actual Loops": 1, "Actual Total Time": 0.047}
          ]}
        ]}
      ]}}]
    """
    private static let semi = """
    [{"Plan": {"Node Type": "Nested Loop", "Join Type": "Semi", "Plan Rows": 27, "Actual Rows": 27.0, "Actual Loops": 1, "Actual Total Time": 0.203, "Inner Unique": false, "Plans": [
        {"Node Type": "Seq Scan", "Parent Relationship": "Outer", "Plan Rows": 30, "Actual Rows": 30.0, "Actual Loops": 1, "Actual Total Time": 0.012},
        {"Node Type": "Index Only Scan", "Parent Relationship": "Inner", "Plan Rows": 9, "Actual Rows": 0.9, "Actual Loops": 30, "Actual Total Time": 0.006}
      ]}}]
    """
    private static let bitmapAnd = """
    [{"Plan": {"Node Type": "Bitmap Heap Scan", "Plan Rows": 881, "Actual Rows": 1000.0, "Actual Loops": 1, "Actual Total Time": 0.688, "Plans": [
        {"Node Type": "BitmapAnd", "Parent Relationship": "Outer", "Plan Rows": 881, "Actual Rows": 0.0, "Actual Loops": 1, "Actual Total Time": 0.478, "Plans": [
          {"Node Type": "Bitmap Index Scan", "Parent Relationship": "Member", "Plan Rows": 9027, "Actual Rows": 9000.0, "Actual Loops": 1, "Actual Total Time": 0.146},
          {"Node Type": "Bitmap Index Scan", "Parent Relationship": "Member", "Plan Rows": 19520, "Actual Rows": 20000.0, "Actual Loops": 1, "Actual Total Time": 0.324}
        ]}
      ]}}]
    """
    private static let exists = """
    [{"Plan": {"Node Type": "Result", "Plan Rows": 1, "Actual Rows": 1.0, "Actual Loops": 1, "Actual Total Time": 0.007, "Plans": [
        {"Node Type": "Seq Scan", "Parent Relationship": "InitPlan", "Subplan Name": "InitPlan 1", "Plan Rows": 600, "Actual Rows": 1.0, "Actual Loops": 1, "Actual Total Time": 0.006}
      ]}}]
    """
    private static let emptyHash = """
    [{"Plan": {"Node Type": "Hash Join", "Join Type": "Inner", "Plan Rows": 2, "Actual Rows": 0.0, "Actual Loops": 1, "Actual Total Time": 0.022, "Inner Unique": true, "Plans": [
        {"Node Type": "Seq Scan", "Parent Relationship": "Outer", "Plan Rows": 600, "Actual Rows": 1.0, "Actual Loops": 1, "Actual Total Time": 0.007},
        {"Node Type": "Hash", "Parent Relationship": "Inner", "Plan Rows": 1, "Actual Rows": 0.0, "Actual Loops": 1, "Actual Total Time": 0.012, "Plans": [
          {"Node Type": "Seq Scan", "Parent Relationship": "Outer", "Plan Rows": 1, "Actual Rows": 0.0, "Actual Loops": 1, "Actual Total Time": 0.011}
        ]}
      ]}}]
    """
    private static let disabled = """
    [{"Plan": {"Node Type": "Aggregate", "Strategy": "Plain", "Plan Rows": 1, "Actual Rows": 1.0, "Actual Loops": 1, "Actual Total Time": 0.29, "Plans": [
        {"Node Type": "Nested Loop", "Parent Relationship": "Outer", "Join Type": "Inner", "Plan Rows": 240, "Actual Rows": 240.0, "Actual Loops": 1, "Actual Total Time": 0.279, "Disabled": true, "Inner Unique": true, "Plans": [
          {"Node Type": "Seq Scan", "Parent Relationship": "Outer", "Plan Rows": 240, "Actual Rows": 240.0, "Actual Loops": 1, "Actual Total Time": 0.012},
          {"Node Type": "Memoize", "Parent Relationship": "Inner", "Plan Rows": 1, "Actual Rows": 1.0, "Actual Loops": 240, "Actual Total Time": 0.001, "Plans": [
            {"Node Type": "Index Only Scan", "Parent Relationship": "Outer", "Plan Rows": 1, "Actual Rows": 1.0, "Actual Loops": 27, "Actual Total Time": 0.009}
          ]}
        ]}
      ]}}]
    """
    private static let cte = """
    [{"Plan": {"Node Type": "CTE Scan", "CTE Name": "t", "Plan Rows": 11, "Actual Rows": 33.0, "Actual Loops": 1, "Actual Total Time": 14.147, "Plans": [
        {"Node Type": "Aggregate", "Parent Relationship": "InitPlan", "Subplan Name": "CTE t", "Strategy": "Hashed", "Plan Rows": 33, "Actual Rows": 33.0, "Actual Loops": 1, "Actual Total Time": 14.141, "Plans": [
          {"Node Type": "Nested Loop", "Parent Relationship": "Outer", "Join Type": "Inner", "Plan Rows": 120000, "Actual Rows": 120000.0, "Actual Loops": 1, "Actual Total Time": 7.986, "Inner Unique": false, "Plans": [
            {"Node Type": "Function Scan", "Parent Relationship": "Outer", "Plan Rows": 200, "Actual Rows": 200.0, "Actual Loops": 1, "Actual Total Time": 0.018},
            {"Node Type": "Materialize", "Parent Relationship": "Inner", "Plan Rows": 600, "Actual Rows": 600.0, "Actual Loops": 200, "Actual Total Time": 0.014, "Plans": [
              {"Node Type": "Seq Scan", "Parent Relationship": "Outer", "Plan Rows": 600, "Actual Rows": 600.0, "Actual Loops": 1, "Actual Total Time": 0.03}
            ]}
          ]}
        ]}
      ]}}]
    """
}
