import Foundation
import Observation

/// O que foi estudado num dia, por chave do diário (`StudyLog.key`): "rust/variaveis1",
/// "sql/chapter:c20". Cada conjunto guarda uma chave uma vez só.
public struct StudyDayRecord: Codable, Equatable, Sendable {
    /// Exercícios e checkpoints resolvidos, perguntas e previsões acertadas.
    public var solved: Set<String> = []
    /// Perguntas e previsões erradas.
    public var missed: Set<String> = []
    /// Itens respondidos ou refeitos na revisão do dia.
    public var reviewed: Set<String> = []
    /// Os revisados que voltaram errados.
    public var reviewMissed: Set<String> = []
    /// Capítulos e leituras lidos até o fim, pela rota: "sql/chapter:c20".
    public var read: Set<String> = []

    public init() {}

    public var isEmpty: Bool { activityCount == 0 }

    /// Quantas coisas foram feitas no dia: uma pergunta errada e depois acertada conta uma vez.
    public var activityCount: Int {
        solved.union(missed).count + reviewed.count + read.count
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        solved = try c.decodeIfPresent(Set<String>.self, forKey: .solved) ?? []
        missed = try c.decodeIfPresent(Set<String>.self, forKey: .missed) ?? []
        reviewed = try c.decodeIfPresent(Set<String>.self, forKey: .reviewed) ?? []
        reviewMissed = try c.decodeIfPresent(Set<String>.self, forKey: .reviewMissed) ?? []
        read = try c.decodeIfPresent(Set<String>.self, forKey: .read) ?? []
    }

    /// Em ordem e sem os conjuntos vazios, para o arquivo não mudar à toa entre gravações.
    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        for (key, set) in [(CodingKeys.solved, solved), (.missed, missed), (.reviewed, reviewed), (.reviewMissed, reviewMissed), (.read, read)]
            where !set.isEmpty {
            try c.encode(set.sorted(), forKey: key)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case solved, missed, reviewed, reviewMissed, read
    }
}

/// O que um curso ou a revisão contam ao histórico.
public enum StudyActivity: Sendable {
    case solved, missed, read
    case reviewed(ReviewOutcome)
}

/// A sequência de dias estudados. Funções puras, testadas com dias fixos.
public enum StudyStreak {
    /// Dias seguidos com estudo terminando hoje ou ontem: hoje sem estudo ainda não quebra a
    /// sequência.
    public static func current(_ days: Set<StudyDay>, today: StudyDay) -> Int {
        var day = days.contains(today) ? today : today.adding(days: -1)
        var count = 0
        while days.contains(day) {
            count += 1
            day = day.adding(days: -1)
        }
        return count
    }

    /// A maior sequência de dias seguidos.
    public static func longest(_ days: Set<StudyDay>) -> Int {
        var best = 0
        var run = 0
        var previous: StudyDay?
        for day in days.sorted() {
            run = previous.map { $0.adding(days: 1) == day } == true ? run + 1 : 1
            best = max(best, run)
            previous = day
        }
        return best
    }
}

/// O histórico de estudo dos nove cursos, dia a dia: `Application Support/LearnThings/history.json`,
/// ao lado do diário. O diário guarda o último estado de cada item; aqui fica o que aconteceu em
/// cada dia, e daí sai a sequência. Zerar um curso não apaga nada daqui.
@MainActor
@Observable
public final class StudyHistory {
    struct State: Codable {
        var days: [String: StudyDayRecord] = [:]
        /// Quando o histórico foi preenchido com as datas que o diário já tinha. Só uma vez.
        var filledAt: Date?

        init() {}

        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            days = try c.decodeIfPresent([String: StudyDayRecord].self, forKey: .days) ?? [:]
            filledAt = try c.decodeIfPresent(Date.self, forKey: .filledAt)
        }
    }

    public private(set) var days: [StudyDay: StudyDayRecord]
    /// Os capítulos lidos em qualquer dia: ler de novo não conta outra vez.
    @ObservationIgnored private var everRead: Set<String>
    @ObservationIgnored private var filledAt: Date?
    @ObservationIgnored private let file: ProgressFile<State>
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: Calendar

    public init(url: URL, now: @escaping () -> Date = Date.init, calendar: Calendar = .current) {
        file = ProgressFile(url: url)
        let state = file.load() ?? State()
        var days: [StudyDay: StudyDayRecord] = [:]
        for (text, record) in state.days {
            if let day = StudyDay(text) { days[day] = record }
        }
        self.days = days
        everRead = days.values.reduce(into: []) { $0.formUnion($1.read) }
        filledAt = state.filledAt
        self.now = now
        self.calendar = calendar
    }

    nonisolated public static var defaultURL: URL {
        LearnResources.applicationSupport.appendingPathComponent("LearnThings/history.json")
    }

    public var today: StudyDay { StudyDay(now(), calendar: calendar) }

    /// Um capítulo conta na primeira vez em que é lido até o fim; os cursos podem avisar sempre.
    public func record(_ activity: StudyActivity, key: String) {
        if case .read = activity {
            guard everRead.insert(key).inserted else { return }
        }
        let day = today
        var record = days[day] ?? StudyDayRecord()
        switch activity {
        case .solved: record.solved.insert(key)
        case .missed: record.missed.insert(key)
        case .read: record.read.insert(key)
        case .reviewed(let outcome):
            record.reviewed.insert(key)
            if outcome == .wrong { record.reviewMissed.insert(key) } else { record.reviewMissed.remove(key) }
        }
        guard record != days[day] else { return }
        days[day] = record
        save()
    }

    /// Na primeira vez, os dias que o diário já sabe: quando cada item foi resolvido e revisado
    /// pela última vez. O progresso de antes do diário não tem datas e fica de fora.
    public func fillIfNeeded(from entries: [String: StudyEntry]) {
        guard filledAt == nil else { return }
        for (key, entry) in entries {
            if let date = entry.firstSolved {
                days[StudyDay(date, calendar: calendar), default: StudyDayRecord()].solved.insert(key)
            }
            if let day = entry.lastReviewed {
                days[day, default: StudyDayRecord()].reviewed.insert(key)
            }
        }
        filledAt = now()
        save()
    }

    /// Os dias com algum estudo.
    public var studiedDays: Set<StudyDay> { Set(days.filter { !$0.value.isEmpty }.keys) }

    public var currentStreak: Int { StudyStreak.current(studiedDays, today: today) }
    public var longestStreak: Int { StudyStreak.longest(studiedDays) }

    public func flush() { file.flush() }

    private func save() {
        var state = State()
        state.days = Dictionary(uniqueKeysWithValues: days.map { ($0.key.description, $0.value) })
        state.filledAt = filledAt
        file.save(state)
    }
}

extension StudyDay {
    /// `yyyy-MM-dd`, como o diário grava.
    public init?(_ text: String) {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }
}
