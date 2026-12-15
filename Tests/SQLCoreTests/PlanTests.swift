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
