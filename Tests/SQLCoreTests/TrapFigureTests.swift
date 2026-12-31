import Foundation
import Testing
@testable import SQLCore

/// The figures of chapter 13: the `TABLESAMPLE` draw, the injected text and the turn of the month,
/// against the server.
extension DatabaseTests {
    @Test(arguments: TableSample.Method.allCases) func theSampleIsTheServers(_ method: TableSample.Method) async throws {
        let c = try Self.grader(fresh: false)
        for (percent, seed) in [(1.0, 42), (0.5, 7), (5, 99), (1, 12)] {
            let found = try await c.exec("SELECT (ctid::text::point)[0]::int AS p, count(*) FROM c13.access_log TABLESAMPLE \(method.rawValue) (\(percent)) REPEATABLE (\(seed)) GROUP BY 1 ORDER BY 1").rows
            let sample = TableSample(method, percent: percent, seed: seed)
            #expect(found == sample.taken.enumerated().filter { $0.element > 0 }.map { ["\($0.offset)", "\($0.element)"] }, "\(method) \(percent) \(seed)")
        }
    }

    @Test(arguments: ["Ana Souza", "x' OR '1'='1", "Joana D'Arc", "x'; DROP TABLE customers; --", "", "'", "''", "x' OR 1=1 --", "a' b", "x' AND ('y' <> name OR true) --", "x' OR", "x' OR NOT name = 'Ana Souza", "x';;--", "x' OR (1=1",
                      "x' UNION SELECT * FROM customers --", "x' UNION ALL SELECT 1 --", "' UNION SELECT cpf FROM customers --", "x' UNION SELECT * FROM customers", "x' UNION customers --", "Ana' --", "x'; blah --",
                      "x' OR name LIKE 'A%", "x' ORDER BY name --", "x' ORDER BY name", "x' OR length(name) > 1 --", "x' || 'y", "x' OR 1 IN (1) --", "x' OR EXISTS (SELECT 1) --"])
    func theInjectedTextIsReadThatWay(_ term: String) async throws {
        let query = InjectedQuery(term), c = try Self.grader(fresh: false)
        _ = try await c.exec("BEGIN; SET LOCAL search_path = public")
        var failure: String?
        do { _ = try await c.exec(query.sql) } catch { failure = "\(error)" }
        // The `DROP` only changes anything if it ran: the table no longer exists inside this transaction.
        if failure == nil, case .parsed(_, let extra) = query.reading {
            #expect(try await c.exec("SELECT to_regclass('public.customers') IS NULL").rows == [[extra.contains { $0.hasPrefix("DROP") } ? "t" : "f"]])
        }
        _ = try await c.exec("ROLLBACK")
        switch query.reading {
        // Read and sent to the server: what it can refuse is the nonexistent column or the column count.
        case .combined: #expect(failure == nil || failure!.contains("42601") == false || failure!.contains("number of columns"), "\(term): \(failure ?? "")")
        case .unread: #expect(failure == nil, "\(term): the figure said it does not know, and it is \(failure ?? "")")
        case .parsed: #expect(failure == nil || failure!.contains("2BP01"), "\(term): \(failure ?? "")")
        case .syntaxError(let near): #expect(failure?.contains(near) == true, "\(term): the figure says near \(near), and the server \(failure ?? "accepted it")")
        }
    }

    @Test(arguments: MonthEdge.Form.allCases) func theMonthEndsWhereTheFigureSays(_ form: MonthEdge.Form) async throws {
        let c = try Self.grader(fresh: false)
        _ = try await c.exec("SET TimeZone = 'America/Sao_Paulo'")
        let count = try await c.exec("SELECT count(*) FROM public.orders WHERE \(MonthEdge.condition(form))").rows
        #expect(count == [["\(MonthEdge.counted(form))"]])
        for order in MonthEdge.orders {
            let found = try await c.exec("SELECT \(MonthEdge.condition(form)), \(MonthEdge.condition(form, april: true)) FROM (VALUES (timestamptz '\(order.instant)-03')) AS p (created_at)").rows
            #expect(found == [[MonthEdge.inMarch(order, form) ? "t" : "f", MonthEdge.inApril(order) ? "t" : "f"]])
            if let number = order.number {
                let stored = try await c.exec("SELECT created_at = timestamptz '\(order.instant)-03' FROM public.orders WHERE id = \(number)").rows
                #expect(stored == [["t"]])
            }
        }
    }
}
