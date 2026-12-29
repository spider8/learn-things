import Foundation
import Testing
@testable import SQLCore

/// As figuras do capítulo 13: o sorteio de `TABLESAMPLE`, o texto injetado e a virada do mês, contra o servidor.
extension DatabaseTests {
    @Test(arguments: TableSample.Method.allCases) func theSampleIsTheServers(_ method: TableSample.Method) async throws {
        let c = try Self.grader(fresh: false)
        for (percent, seed) in [(1.0, 42), (0.5, 7), (5, 99), (1, 12)] {
            let found = try await c.exec("SELECT (ctid::text::point)[0]::int AS p, count(*) FROM c13.acessos TABLESAMPLE \(method.rawValue) (\(percent)) REPEATABLE (\(seed)) GROUP BY 1 ORDER BY 1").rows
            let sample = TableSample(method, percent: percent, seed: seed)
            #expect(found == sample.taken.enumerated().filter { $0.element > 0 }.map { ["\($0.offset)", "\($0.element)"] }, "\(method) \(percent) \(seed)")
        }
    }

    @Test(arguments: ["Ana Souza", "x' OR '1'='1", "Joana D'Arc", "x'; DROP TABLE clientes; --", "", "'", "''", "x' OR 1=1 --", "a' b", "x' AND ('y' <> nome OR true) --", "x' OR", "x' OR NOT nome = 'Ana Souza", "x';;--", "x' OR (1=1",
                      "x' UNION SELECT * FROM clientes --", "x' UNION ALL SELECT 1 --", "' UNION SELECT cpf FROM clientes --", "x' UNION SELECT * FROM clientes", "x' UNION clientes --", "Ana' --", "x'; blah --",
                      "x' OR nome LIKE 'A%", "x' ORDER BY nome --", "x' ORDER BY nome", "x' OR length(nome) > 1 --", "x' || 'y", "x' OR 1 IN (1) --", "x' OR EXISTS (SELECT 1) --"])
    func theInjectedTextIsReadThatWay(_ term: String) async throws {
        let query = InjectedQuery(term), c = try Self.grader(fresh: false)
        _ = try await c.exec("BEGIN; SET LOCAL search_path = public")
        var failure: String?
        do { _ = try await c.exec(query.sql) } catch { failure = "\(error)" }
        // O `DROP` só muda alguma coisa se rodou: a tabela não existe mais dentro desta transação.
        if failure == nil, case .parsed(_, let extra) = query.reading {
            #expect(try await c.exec("SELECT to_regclass('public.clientes') IS NULL").rows == [[extra.contains { $0.hasPrefix("DROP") } ? "t" : "f"]])
        }
        _ = try await c.exec("ROLLBACK")
        switch query.reading {
        // Lido e mandado ao servidor: o que ele pode recusar é a coluna que não existe ou a conta de colunas.
        case .combined: #expect(failure == nil || failure!.contains("42601") == false || failure!.contains("number of columns"), "\(term): \(failure ?? "")")
        case .unread: #expect(failure == nil, "\(term): a figura disse que não sabe, e é \(failure ?? "")")
        case .parsed: #expect(failure == nil || failure!.contains("2BP01"), "\(term): \(failure ?? "")")
        case .syntaxError(let near): #expect(failure?.contains(near) == true, "\(term): a figura diz perto de \(near), e o servidor \(failure ?? "aceitou")")
        }
    }

    @Test(arguments: MonthEdge.Form.allCases) func theMonthEndsWhereTheFigureSays(_ form: MonthEdge.Form) async throws {
        let c = try Self.grader(fresh: false)
        _ = try await c.exec("SET TimeZone = 'America/Sao_Paulo'")
        let count = try await c.exec("SELECT count(*) FROM public.pedidos WHERE \(MonthEdge.condition(form))").rows
        #expect(count == [["\(MonthEdge.counted(form))"]])
        for order in MonthEdge.orders {
            let found = try await c.exec("SELECT \(MonthEdge.condition(form)), \(MonthEdge.condition(form, april: true)) FROM (VALUES (timestamptz '\(order.instant)-03')) AS p (criado_em)").rows
            #expect(found == [[MonthEdge.inMarch(order, form) ? "t" : "f", MonthEdge.inApril(order) ? "t" : "f"]])
            if let number = order.number {
                let stored = try await c.exec("SELECT criado_em = timestamptz '\(order.instant)-03' FROM public.pedidos WHERE id = \(number)").rows
                #expect(stored == [["t"]])
            }
        }
    }
}
