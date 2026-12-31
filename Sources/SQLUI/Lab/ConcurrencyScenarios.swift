import Foundation
import LearnCore
import SQLCore

// The scripts come from Resources/sql/<idioma>/concurrency.json (ConcurrencyScenario, in SQLCore).

extension ConcurrencyWatch {
    func title(language lang: AppLanguage) -> String {
        let list = ids.map(String.init).joined(separator: ", ")
        return ids.count == 1 ? "\(table), id = \(list)" : lang.t("\(table), id in (\(list))", "\(table), id em (\(list))")
    }
}

extension ConcurrencyScenario {
    func entries(_ isolation: ConcurrencyLab.Isolation) -> [ConcurrencyLab.Entry] {
        steps.enumerated().map { i, step in
            ConcurrencyLab.Entry(id: i, side: step.side, sql: step.sql.replacingOccurrences(of: "{iso}", with: isolation.rawValue), note: step.note)
        }
    }
}
