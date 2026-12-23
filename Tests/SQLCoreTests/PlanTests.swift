import Testing
import SQLCore

/// O subtítulo de um nó sem tabela nem índice usa o primeiro detalhe; um número vai com a unidade.
@Test func planSubtitleGivesBareNumbersAUnit() throws {
    let json = """
    [{"Plan": {"Node Type": "Hash Join", "Hash Cond": "(i.pedido_id = p.id)", "Plans": [
      {"Node Type": "Seq Scan", "Relation Name": "itens", "Alias": "i"},
      {"Node Type": "Hash", "Hash Buckets": 1024, "Peak Memory Usage": 9, "Plans": [
        {"Node Type": "Gather", "Workers Launched": 2, "Plans": [
          {"Node Type": "Seq Scan", "Relation Name": "pedidos", "Alias": "p"}
        ]}
      ]}
    ]}}]
    """
    let plan = try #require(Plan(json: json))
    let subtitles = plan.root.flattened.map(\.node.subtitle)
    #expect(subtitles == ["(i.pedido_id = p.id)", "itens i", "9 kB", "2 workers", "pedidos p"])
}

/// Quem parou de ser lido por causa de um Limit não errou a estimativa; quem está abaixo do Sort
/// foi lido até o fim e conta. Um Limit que não encheu não cortou nada.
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
