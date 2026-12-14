import Foundation

/// Um item na fila da revisão.
public struct ReviewRef: Hashable, Sendable {
    public let course: CourseID
    public let id: String

    public init(course: CourseID, id: String) {
        self.course = course
        self.id = id
    }
}

/// Como foi uma revisão.
public enum ReviewOutcome: Sendable {
    case right
    /// Acertou com ajuda (um exercício refeito com dicas): fica no mesmo degrau.
    case hard
    case wrong
}

/// A escada de intervalos e a fila do dia. Funções puras, testadas com dias fixos.
public enum StudySchedule {
    /// Os intervalos de cada degrau, em dias. Depois do último, o item volta a cada `beyond`.
    public static let intervals = [1, 3, 7, 21, 60]
    public static let beyond = 120

    /// Quantos itens a revisão de um dia tem, no máximo.
    public static let dailyLimit = 15
    /// Quantos itens que nunca passaram pela revisão (os do progresso de antes do diário) entram
    /// por dia: sem isso, o primeiro dia teria todos de uma vez.
    public static let newPerDay = 5
    /// Os exercícios para refazer ocupam no máximo metade do dia, para a revisão não virar uma
    /// sessão de duas horas.
    public static let redoLimit = 7

    public static func interval(at step: Int) -> Int {
        step < intervals.count ? intervals[step] : beyond
    }

    /// O item depois de uma revisão feita em `day`.
    public static func apply(_ outcome: ReviewOutcome, to entry: StudyEntry, on day: StudyDay) -> StudyEntry {
        var next = entry
        let step = entry.step ?? 0
        if entry.step == nil { next.introduced = day }
        switch outcome {
        case .right:
            next.step = step + 1
            next.streak += 1
        case .hard:
            next.step = step
            next.streak = 0
        case .wrong:
            next.step = 0
            next.streak = 0
            next.missed += 1
        }
        next.due = day.adding(days: interval(at: next.step!))
        next.lastReviewed = day
        return next
    }

    /// O que falta da revisão de `today`: primeiro o que venceu, do mais atrasado ao mais recente;
    /// depois, até `newPerDay`, itens que ainda não passaram pela revisão, os pontos fracos
    /// antes. O que já foi revisado hoje sai dos limites, para a fila não se refazer cheia a
    /// cada resposta. Só entram itens dos catálogos cuja forma de revisão está em `allowed`. Os
    /// cursos se intercalam.
    public static func queue(
        entries: [String: StudyEntry],
        catalogs: [(CourseID, [StudyItem])],
        today: StudyDay,
        allowed: Set<StudyItem.Review> = [.inline],
        limit: Int = dailyLimit,
        newLimit: Int = newPerDay,
        redoLimit: Int = redoLimit
    ) -> [ReviewRef] {
        struct Candidate {
            let ref: ReviewRef
            let entry: StudyEntry
            let redo: Bool
        }
        let candidates = catalogs.flatMap { course, items in
            items.compactMap { item -> Candidate? in
                guard allowed.contains(item.review), let entry = entries[StudyLog.key(course, item.id)] else { return nil }
                return Candidate(ref: ReviewRef(course: course, id: item.id), entry: entry, redo: item.review == .redo)
            }
        }
        let due = candidates
            .enumerated()
            .filter { $0.element.entry.step != nil && $0.element.entry.due.map { $0 <= today } == true }
            .sorted { ($0.element.entry.due!, $0.offset) < ($1.element.entry.due!, $1.offset) }
            .map(\.element)
        let fresh = candidates.filter { $0.entry.step == nil && ($0.entry.solved || $0.entry.missed > 0) }
        let freshOrdered = fresh.filter(\.entry.isWeak) + fresh.filter { !$0.entry.isWeak }

        let reviewed = candidates.filter { $0.entry.lastReviewed == today }
        let limit = limit - reviewed.count
        let newLimit = newLimit - candidates.count { $0.entry.introduced == today }
        var picked: [Candidate] = []
        var redos = reviewed.count(where: \.redo)
        func take(_ list: [Candidate], upTo cap: Int) {
            var taken = 0
            for candidate in list where picked.count < limit && taken < cap {
                if candidate.redo {
                    guard redos < redoLimit else { continue }
                    redos += 1
                }
                picked.append(candidate)
                taken += 1
            }
        }
        take(due, upTo: limit)
        take(freshOrdered, upTo: newLimit)
        return interleave(picked.map(\.ref))
    }

    /// Mantém a ordem, mas evita dois itens seguidos do mesmo curso enquanto houver outro.
    public static func interleave(_ refs: [ReviewRef]) -> [ReviewRef] {
        var rest = refs
        var out: [ReviewRef] = []
        while !rest.isEmpty {
            let index = rest.firstIndex { $0.course != out.last?.course } ?? 0
            out.append(rest.remove(at: index))
        }
        return out
    }

    /// Quando é a próxima revisão depois de hoje e quantos itens ela tem, para a tela vazia.
    public static func nextDue(entries: [String: StudyEntry], catalogs: [(CourseID, [StudyItem])], after today: StudyDay,
                               allowed: Set<StudyItem.Review> = [.inline]) -> (day: StudyDay, count: Int)? {
        let days = catalogs.flatMap { course, items in
            items.compactMap { item -> StudyDay? in
                guard allowed.contains(item.review), let entry = entries[StudyLog.key(course, item.id)],
                      entry.step != nil, let due = entry.due, due > today else { return nil }
                return due
            }
        }
        guard let first = days.min() else { return nil }
        return (first, days.count { $0 == first })
    }
}
