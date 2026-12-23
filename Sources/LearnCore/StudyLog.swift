import Foundation
import Observation

/// Um dia do calendário local, gravado como `yyyy-MM-dd`. A revisão é decidida por dia: com um
/// `Date` cru, um item mudava de dia quando o fuso mudava.
public struct StudyDay: Hashable, Comparable, Sendable, Codable, CustomStringConvertible {
    public let year: Int
    public let month: Int
    public let day: Int

    public init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    public init(_ date: Date, calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: c.year!, month: c.month!, day: c.day!)
    }

    /// A conta é feita em UTC, onde todo dia tem 24 horas.
    public func adding(days: Int) -> StudyDay {
        let utc = Self.utc
        let date = utc.date(from: DateComponents(year: year, month: month, day: day))!
        return StudyDay(utc.date(byAdding: .day, value: days, to: date)!, calendar: utc)
    }

    /// Quantos dias faltam até `other` (negativo se já passou).
    public func days(until other: StudyDay) -> Int {
        let utc = Self.utc
        let from = utc.date(from: DateComponents(year: year, month: month, day: day))!
        let to = utc.date(from: DateComponents(year: other.year, month: other.month, day: other.day))!
        return utc.dateComponents([.day], from: from, to: to).day!
    }

    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    public static func < (a: StudyDay, b: StudyDay) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }

    public var description: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    public init(from decoder: any Decoder) throws {
        let text = try decoder.singleValueContainer().decode(String.self)
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "dia inválido: \(text)"))
        }
        self.init(year: parts[0], month: parts[1], day: parts[2])
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(description)
    }
}

/// A ajuda que o aluno usou num item até o primeiro acerto.
public enum StudyHelp: String, Codable, Sendable, Comparable {
    case none, hints, solution

    private var rank: Int {
        switch self {
        case .none: 0
        case .hints: 1
        case .solution: 2
        }
    }

    public static func < (a: StudyHelp, b: StudyHelp) -> Bool { a.rank < b.rank }
}

/// O que o diário sabe de um item: quando foi resolvido, com quanta ajuda, quantas vezes o aluno
/// errou e quando ele volta na revisão.
public struct StudyEntry: Codable, Equatable, Sendable {
    public var solved = false
    /// `nil` num item que veio do progresso de antes do diário, que não tinha datas.
    public var firstSolved: Date?
    /// Veio do progresso de antes do diário.
    public var seeded = false
    public var help: StudyHelp = .none
    /// Respostas erradas: uma previsão, uma pergunta, uma revisão.
    public var missed = 0
    /// Acertos seguidos na revisão. Dois tiram o item dos pontos fracos.
    public var streak = 0
    /// O degrau na escada de intervalos; `nil` enquanto o item não está na fila de revisão.
    public var step: Int?
    public var due: StudyDay?
    public var lastReviewed: StudyDay?
    /// O dia em que um item do progresso de antes do diário entrou na revisão: a fila só
    /// admite uns poucos desses por dia.
    public var introduced: StudyDay?

    public init() {}

    /// Resolvido com ajuda, ou respondido errado, e ainda não acertado duas vezes seguidas na
    /// revisão.
    public var isWeak: Bool {
        ((solved && help != .none) || missed > 0) && streak < 2
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        solved = try c.decodeIfPresent(Bool.self, forKey: .solved) ?? false
        firstSolved = try c.decodeIfPresent(Date.self, forKey: .firstSolved)
        seeded = try c.decodeIfPresent(Bool.self, forKey: .seeded) ?? false
        help = try c.decodeIfPresent(StudyHelp.self, forKey: .help) ?? .none
        missed = try c.decodeIfPresent(Int.self, forKey: .missed) ?? 0
        streak = try c.decodeIfPresent(Int.self, forKey: .streak) ?? 0
        step = try c.decodeIfPresent(Int.self, forKey: .step)
        due = try c.decodeIfPresent(StudyDay.self, forKey: .due)
        lastReviewed = try c.decodeIfPresent(StudyDay.self, forKey: .lastReviewed)
        introduced = try c.decodeIfPresent(StudyDay.self, forKey: .introduced)
    }
}

/// O que um curso conta ao diário.
public enum StudyEvent: Sendable {
    /// O aluno abriu uma dica.
    case hint
    /// O aluno abriu a solução.
    case solution
    /// Os testes passaram, a previsão ou a pergunta acertou. Repetir não muda nada.
    case solved
    /// A previsão ou a pergunta errou.
    case missed
}

@MainActor
public protocol StudyRecorder: AnyObject {
    func record(_ event: StudyEvent, item: String, course: CourseID)
    /// Um capítulo ou uma leitura foi lido até o fim: conta como estudo no histórico. `route` é a
    /// rota da tela, como em `-route` ("chapter:c20").
    func recordRead(route: String, course: CourseID)
    /// O progresso do curso foi zerado e já está gravado no disco.
    func courseWasReset(_ course: CourseID)
}

/// O diário visto de dentro de um curso: o curso conta o que aconteceu num item seu, sem saber
/// onde nem como isso é guardado.
@MainActor
public struct CourseStudy {
    public let course: CourseID
    /// Onde a leitura de cada capítulo ficou.
    public let readingPlaces = ReadingPlaces()
    private let recorder: (any StudyRecorder)?

    public init(course: CourseID, recorder: (any StudyRecorder)?) {
        self.course = course
        self.recorder = recorder
    }

    /// Um curso que não conta nada a ninguém.
    public static func none(_ course: CourseID) -> CourseStudy {
        CourseStudy(course: course, recorder: nil)
    }

    public func record(_ event: StudyEvent, _ item: String) {
        recorder?.record(event, item: item, course: course)
    }

    /// Chame quando o curso marca um capítulo ou uma leitura como lido, com a rota da tela.
    public func read(_ route: String) {
        recorder?.recordRead(route: route, course: course)
    }

    /// Chame depois de gravar no disco o progresso zerado.
    public func progressWasReset() {
        readingPlaces.forget()
        recorder?.courseWasReset(course)
    }
}

/// O diário de estudo dos cursos, num arquivo só para os dois idiomas (os ids são os
/// mesmos): `Application Support/LearnThings/study-log.json`. O progresso de cada curso continua
/// dele; aqui ficam as datas, a ajuda usada e a agenda da revisão.
@MainActor
@Observable
public final class StudyLog: StudyRecorder {
    /// O que cada curso já tinha no progresso, lido do disco. Roda fora da thread principal.
    public typealias Seeder = @Sendable () -> [StudySeed]

    struct State: Codable {
        var entries: [String: StudyEntry] = [:]
        /// Quando o progresso de antes do diário foi lido. Só uma vez.
        var seededAt: Date?

        init() {}

        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            entries = try c.decodeIfPresent([String: StudyEntry].self, forKey: .entries) ?? [:]
            seededAt = try c.decodeIfPresent(Date.self, forKey: .seededAt)
        }
    }

    public private(set) var entries: [String: StudyEntry]
    @ObservationIgnored private var seededAt: Date?
    @ObservationIgnored private let file: ProgressFile<State>
    @ObservationIgnored private let seeders: [CourseID: Seeder]
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: Calendar
    /// O que acontece em cada dia, para a sequência e a página Histórico.
    public let history: StudyHistory?

    public init(url: URL, seeders: [CourseID: Seeder] = [:], history: StudyHistory? = nil, now: @escaping () -> Date = Date.init, calendar: Calendar = .current) {
        file = ProgressFile(url: url)
        let state = file.load() ?? State()
        entries = state.entries
        seededAt = state.seededAt
        self.seeders = seeders
        self.history = history
        self.now = now
        self.calendar = calendar
        history?.fillIfNeeded(from: entries)
    }

    nonisolated public static var defaultURL: URL {
        LearnResources.applicationSupport.appendingPathComponent("LearnThings/study-log.json")
    }

    public var today: StudyDay { StudyDay(now(), calendar: calendar) }

    nonisolated public static func key(_ course: CourseID, _ id: String) -> String { "\(course.rawValue)/\(id)" }

    public func entry(_ course: CourseID, _ id: String) -> StudyEntry? { entries[Self.key(course, id)] }

    public func record(_ event: StudyEvent, item: String, course: CourseID) {
        let key = Self.key(course, item)
        var entry = entries[key] ?? StudyEntry()
        switch event {
        case .hint:
            if !entry.solved { entry.help = max(entry.help, .hints) }
        case .solution:
            if !entry.solved { entry.help = max(entry.help, .solution) }
        case .solved:
            guard !entry.solved else { return }
            entry.solved = true
            entry.firstSolved = now()
            if entry.step == nil { enqueue(&entry) }
            history?.record(.solved, key: key)
        case .missed:
            // Uma previsão ou uma pergunta errada entra na fila mesmo sem estar resolvida: é
            // justamente o que precisa voltar.
            entry.missed += 1
            entry.streak = 0
            enqueue(&entry)
            history?.record(.missed, key: key)
        }
        guard entry != entries[key] else { return }
        entries[key] = entry
        save()
    }

    /// Uma revisão feita hoje: o item sobe ou volta na escada (`StudySchedule.apply`).
    public func review(_ ref: ReviewRef, _ outcome: ReviewOutcome) {
        let key = Self.key(ref.course, ref.id)
        let entry = StudySchedule.apply(outcome, to: entries[key] ?? StudyEntry(), on: today)
        entries[key] = entry
        save()
        history?.record(.reviewed(outcome), key: key)
    }

    public func recordRead(route: String, course: CourseID) {
        history?.record(.read, key: Self.key(course, route))
    }

    public func courseWasReset(_ course: CourseID) {
        let prefix = course.rawValue + "/"
        entries = entries.filter { !$0.key.hasPrefix(prefix) }
        save()
        // O outro idioma pode ter ficado com o que tinha: ele volta como progresso antigo.
        guard let seeder = seeders[course] else { return }
        Task {
            let seeds = await Self.run([course: seeder])
            for (course, list) in seeds { merge(list, into: course) }
        }
    }

    /// Lê, uma vez, o progresso que os cursos já tinham antes do diário.
    public func seedIfNeeded() async {
        guard seededAt == nil else { return }
        let seeds = await Self.run(seeders)
        for (course, list) in seeds { merge(list, into: course) }
        seededAt = now()
        save()
    }

    /// O que veio do progresso entra junto com o que o diário já tem: o que um curso contou
    /// enquanto a leitura corria não se perde.
    func merge(_ seeds: [StudySeed], into course: CourseID) {
        var changed = false
        for seed in seeds {
            let key = Self.key(course, seed.id)
            var entry = entries[key] ?? StudyEntry()
            if seed.solved && !entry.solved {
                entry.solved = true
                entry.seeded = true
            }
            entry.help = max(entry.help, seed.help)
            entry.missed = max(entry.missed, seed.missed)
            guard entry != entries[key] else { continue }
            entries[key] = entry
            changed = true
        }
        if changed { save() }
    }

    public func flush() {
        file.flush()
        history?.flush()
    }

    /// Um item entra (ou volta) no primeiro degrau: amanhã.
    private func enqueue(_ entry: inout StudyEntry) {
        entry.step = 0
        entry.due = today.adding(days: 1)
    }

    private func save() { file.save(State(entries: entries, seededAt: seededAt)) }

    @concurrent
    nonisolated private static func run(_ seeders: [CourseID: Seeder]) async -> [(CourseID, [StudySeed])] {
        await withTaskGroup { group in
            for (course, seeder) in seeders {
                group.addTask { (course, seeder()) }
            }
            return await group.reduce(into: []) { $0.append($1) }
        }
    }
}

private extension StudyLog.State {
    init(entries: [String: StudyEntry], seededAt: Date?) {
        self.init()
        self.entries = entries
        self.seededAt = seededAt
    }
}
