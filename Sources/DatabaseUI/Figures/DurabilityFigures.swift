import LearnCore
import LearnUI
import SwiftUI

enum DurabilityFigures: String, FigureGroup {
    case writePath = "write-path"
    case crashPoints = "crash-points"

    var body: some View {
        switch self {
        case .writePath: WritePathFigure()
        case .crashPoints: CrashPointsFigure()
        }
    }
}

// MARK: From the program to the disk

/// Three pages and how far down each one went. The calls take down everything above their level;
/// the cut erases whatever didn't reach the disk.
nonisolated struct WritePath: Equatable, Sendable {
    enum Floor: Int, CaseIterable, Sendable { case program, system, drive, disk }
    enum Action: Sendable { case write, fsync, full, system, cut }

    static let pages = [7, 3, 9]
    /// Measured on a Mac with an SSD: 1 µs for a 4 KB `write`, 31 with an `fsync` after it, 3.8 ms
    /// with an `F_FULLFSYNC`.
    static let cost: [Action: Int] = [.write: 1, .fsync: 30, .full: 3_799]

    private(set) var floors: [Floor] = [.program, .program, .program]
    private(set) var microseconds = 0
    private(set) var last: Action?
    /// The page the last action moved, when it was only one.
    private(set) var moved: Int?

    var dark: Bool { last == .cut }
    var safe: [Int] { Self.pages.indices.filter { floors[$0] == .disk }.map { Self.pages[$0] } }
    /// Those written before the last one that went down and that aren't on disk yet: the ones it overtook.
    var overtaken: [Int] {
        guard let moved, let i = Self.pages.firstIndex(of: moved) else { return [] }
        return Self.pages.indices.prefix(i).filter { floors[$0] != .disk }.map { Self.pages[$0] }
    }
    /// Those the program wrote and the crash took away.
    var lost: [Int] { Self.pages.indices.filter { floors[$0] == .system || floors[$0] == .drive }.map { Self.pages[$0] } }

    func can(_ action: Action) -> Bool {
        guard !dark else { return false }
        return switch action {
        case .write: floors.contains(.program)
        case .fsync, .system: floors.contains(.system)
        case .full: floors.contains(.system) || floors.contains(.drive)
        case .cut: true
        }
    }

    mutating func run(_ action: Action) {
        guard can(action) else { return }
        moved = nil
        switch action {
        case .write:
            let i = floors.firstIndex(of: .program)!
            floors[i] = .system
            moved = Self.pages[i]
        case .fsync: floors = floors.map { $0 == .system ? .drive : $0 }
        case .full: floors = floors.map { $0 == .program ? $0 : .disk }
        case .system:
            // The system picks the order: here, the one written last goes down before the others.
            let i = floors.lastIndex(of: .system)!
            floors[i] = .disk
            moved = Self.pages[i]
        case .cut: break
        }
        microseconds += Self.cost[action] ?? 0
        last = action
    }
}

private struct WritePathFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.figureStep) private var photographed
    @Namespace private var space
    @State private var played = WritePath()

    private static let script: [WritePath.Action] = [.write, .full, .write, .write, .system, .cut]

    private var path: WritePath {
        guard let photographed else { return played }
        var path = WritePath()
        Self.script.prefix(photographed).forEach { path.run($0) }
        return path
    }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                ForEach(WritePath.Floor.allCases, id: \.self, content: floor)
            }
            .animation(still ? nil : .smooth(duration: 0.5), value: played)
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    action(.write, "write", "square.and.pencil")
                    action(.fsync, "fsync", "arrow.down.to.line")
                    action(.full, "F_FULLFSYNC", "arrow.down.to.line.compact")
                }
                FlowLayout(spacing: 8) {
                    action(.system, lang.t("Let the system act", "Deixar o sistema agir"), "gearshape")
                    action(.cut, lang.t("Cut the power", "Cortar a energia"), "bolt.fill")
                    Button { played = WritePath() } label: { Label(lang.t("Restart", "Recomeçar"), systemImage: "arrow.counterclockwise") }
                        .disabled(path == WritePath())
                }
            }
            .figureControls()
            FigureNote(text(path), reserving: longest, lines: .center).frame(maxWidth: 540)
        }
        .frame(maxWidth: 560 * scale.figureScale)
    }

    private func action(_ action: WritePath.Action, _ title: String, _ symbol: String) -> some View {
        Button { played.run(action) } label: { Label(title, systemImage: symbol) }.disabled(!path.can(action))
    }

    private func floor(_ floor: WritePath.Floor) -> some View {
        let disk = floor == .disk
        let tint = path.dark && !disk ? Theme.fail : disk ? TokenPalette.identifier : Theme.tertiary
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        let inside = WritePath.pages.indices.filter { path.floors[$0] == floor }
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                FigureTitle(name(floor), color: disk ? TokenPalette.identifier : Theme.text)
                FigureNote(caption(floor))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                ForEach(WritePath.pages.indices, id: \.self) { i in
                    ZStack {
                        Color.clear
                        if path.floors[i] == floor {
                            page(WritePath.pages[i], lost: path.dark && !disk).matchedGeometryEffect(id: i, in: space)
                        }
                    }
                    .frame(width: 44 * scale.figureScale, height: 40 * scale.figureScale)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(tint.opacity(disk ? 0.16 : path.dark ? 0.08 : 0.06), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(disk ? 0.8 : 0.45), style: StrokeStyle(lineWidth: disk ? 1.5 : 1, dash: disk ? [] : [5, 4])))
        .accessibilityElement(children: .ignore)
        // In the name, not in the value: a group's value doesn't reach the screen reader.
        .accessibilityLabel(name(floor) + ": " + (inside.isEmpty ? lang.t("empty", "vazio") : list(inside.map { WritePath.pages[$0] })))
    }

    private func page(_ number: Int, lost: Bool) -> some View {
        let tint = lost ? Theme.fail : TokenPalette.identifier
        let shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        return Text("\(number)")
            .font(Theme.scaled(16, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit())
            .foregroundStyle(tint)
            .strikethrough(lost, color: Theme.fail)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(tint.opacity(lost ? 0 : 0.22), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(0.8), style: StrokeStyle(lineWidth: 1.2, dash: lost ? [4, 3] : [])))
    }

    private func name(_ floor: WritePath.Floor) -> String {
        switch floor {
        case .program: lang.t("program", "programa")
        case .system: lang.t("system cache", "cache do sistema")
        case .drive: lang.t("cache inside the disk", "cache do disco")
        case .disk: lang.t("disk", "disco")
        }
    }

    private func caption(_ floor: WritePath.Floor) -> String {
        switch floor {
        case .program: lang.t("still has not written", "ainda não gravou")
        case .system: lang.t("here when `write` returns", "aqui quando o `write` volta")
        case .drive: lang.t("here when `fsync` returns, on a Mac", "aqui quando o `fsync` volta, num Mac")
        case .disk: lang.t("here when `F_FULLFSYNC` returns", "aqui quando o `F_FULLFSYNC` volta")
        }
    }

    private func time(_ path: WritePath) -> String {
        let value = path.microseconds
        guard value >= 1_000 else { return "\(value) µs" }
        return (Double(value) / 1_000).formatted(.number.precision(.fractionLength(1)).locale(lang.locale)) + " ms"
    }

    private func text(_ path: WritePath) -> String {
        let wait = lang.t("Waiting so far: **\(time(path))**.", "Espera até aqui: **\(time(path))**.")
        guard let last = path.last else {
            return lang.t("Three pages to write, in the order 7, 3, 9. A program thinks each one is written as soon as the call returns.",
                          "Três páginas para gravar, na ordem 7, 3, 9. Para o programa, cada uma está gravada assim que a chamada volta.")
        }
        switch last {
        case .write:
            return lang.t("Page \(path.moved!) is a copy in the memory of the system. \(wait)", "A página \(path.moved!) é uma cópia na memória do sistema. \(wait)")
        case .fsync:
            return lang.t("The system handed over what it had, and the disk keeps it in its own memory. \(wait)", "O sistema entregou o que tinha, e o disco guarda na memória dele. \(wait)")
        case .full:
            return lang.t("Now it is on the disk: a power cut no longer reaches it. \(wait)", "Agora está no disco: um corte de energia não alcança mais. \(wait)")
        case .system:
            guard !path.overtaken.isEmpty else {
                return lang.t("The system took page \(path.moved!) down by itself, when it wanted: the program did not ask, and nobody tells it.",
                              "O sistema desceu a página \(path.moved!) sozinho, quando quis: o programa não pediu, e ninguém avisa.")
            }
            return lang.t("The system took page \(path.moved!) down by itself, when it wanted and before \(list(path.overtaken)), which \(path.overtaken.count == 1 ? "was" : "were") written first. The order of the calls does not count.",
                          "O sistema desceu a página \(path.moved!) sozinho, quando quis e antes d\(list(path.overtaken)), que \(path.overtaken.count == 1 ? "foi gravada" : "foram gravadas") primeiro. A ordem das chamadas não vale.")
        case .cut:
            if path.floors.allSatisfy({ $0 == .program }) {
                return lang.t("Nothing had been written yet, so nothing was lost.", "Nada tinha sido gravado ainda, então nada se perdeu.")
            }
            if path.lost.isEmpty {
                return lang.t("Nothing that was written was lost.", "Nada do que foi gravado se perdeu.")
            }
            let kept = path.safe.isEmpty ? lang.t("The disk has none of them", "O disco não tem nenhuma") : lang.t("The disk has \(list(path.safe))", "O disco tem \(list(path.safe))")
            return lang.t("\(kept). The program thought \(list(path.lost)) \(path.lost.count == 1 ? "was" : "were") written, and \(path.lost.count == 1 ? "it is" : "they are") gone.",
                          "\(kept). O programa achava que \(list(path.lost, article: true)) \(path.lost.count == 1 ? "estava gravada, e ela sumiu" : "estavam gravadas, e elas sumiram").")
        }
    }

    private func list(_ pages: [Int], article: Bool = false) -> String {
        let numbers = pages.map(String.init).formatted(.list(type: .and).locale(lang.locale))
        let one = pages.count == 1
        return lang.t("\(one ? "page" : "pages") \(numbers)", "\(one ? "a página" : "as páginas") \(numbers)")
    }

    private var longest: [String] {
        let runs: [[WritePath.Action]] = [[.write, .full, .write, .write, .cut], [.write, .write, .write, .system], [.write, .fsync], []]
        return runs.map { actions in
            var path = WritePath()
            actions.forEach { path.run($0) }
            return text(path)
        }
    }
}

// MARK: A crash at each step of a commit

/// The transfer of 30 from Ana (page 2) to Bia (page 5), from the first byte written to the last,
/// in each mode: what the disk has after each step, and what is read when the file is opened again.
/// The test builds each of these disks with SQLite files and lets SQLite recover.
nonisolated struct CommitWalk: Sendable {
    enum Mode: CaseIterable, Sendable { case journal, wal }
    enum Held: Sendable {
        case none
        /// Written and not synced: in a crash, it may or may not be on disk.
        case loose
        case safe
        /// The journal deleted, with the directory not yet synced: it may reappear.
        case leaving
    }
    enum Outcome: Sendable { case before, after }
    enum Action: Sendable {
        case start, saveOld, syncJournal, count, page2, page5, syncDatabase, delete, directory
        case frame1, frame2, syncLog, copy2, copy5
    }
    struct Step: Sendable {
        let action: Action
        /// In the journal: the old versions of pages 2 and 5 and the count in the header. In the
        /// WAL: frames 1 and 2.
        let side: [Held]
        /// The new versions of pages 2 and 5 in the database file.
        let database: [Held]
        let syncs: Int
        /// Pages written, in either of the two files.
        let pages: Int
        let outcomes: Set<Outcome>
    }

    static func steps(_ mode: Mode) -> [Step] {
        switch mode {
        case .journal: [
            Step(action: .start, side: [.none, .none, .none], database: [.none, .none], syncs: 0, pages: 0, outcomes: [.before]),
            Step(action: .saveOld, side: [.loose, .loose, .none], database: [.none, .none], syncs: 0, pages: 2, outcomes: [.before]),
            Step(action: .syncJournal, side: [.safe, .safe, .none], database: [.none, .none], syncs: 1, pages: 2, outcomes: [.before]),
            Step(action: .count, side: [.safe, .safe, .safe], database: [.none, .none], syncs: 2, pages: 2, outcomes: [.before]),
            Step(action: .page2, side: [.safe, .safe, .safe], database: [.loose, .none], syncs: 2, pages: 3, outcomes: [.before]),
            Step(action: .page5, side: [.safe, .safe, .safe], database: [.loose, .loose], syncs: 2, pages: 4, outcomes: [.before]),
            Step(action: .syncDatabase, side: [.safe, .safe, .safe], database: [.safe, .safe], syncs: 3, pages: 4, outcomes: [.before]),
            Step(action: .delete, side: [.leaving, .leaving, .leaving], database: [.safe, .safe], syncs: 3, pages: 4, outcomes: [.before, .after]),
            Step(action: .directory, side: [.none, .none, .none], database: [.safe, .safe], syncs: 3, pages: 4, outcomes: [.after]),
        ]
        case .wal: [
            Step(action: .start, side: [.none, .none], database: [.none, .none], syncs: 0, pages: 0, outcomes: [.before]),
            Step(action: .frame1, side: [.loose, .none], database: [.none, .none], syncs: 0, pages: 1, outcomes: [.before]),
            Step(action: .frame2, side: [.loose, .loose], database: [.none, .none], syncs: 0, pages: 2, outcomes: [.before, .after]),
            Step(action: .syncLog, side: [.safe, .safe], database: [.none, .none], syncs: 1, pages: 2, outcomes: [.after]),
            Step(action: .copy2, side: [.safe, .safe], database: [.loose, .none], syncs: 1, pages: 3, outcomes: [.after]),
            Step(action: .copy5, side: [.safe, .safe], database: [.loose, .loose], syncs: 1, pages: 4, outcomes: [.after]),
            Step(action: .syncDatabase, side: [.safe, .safe], database: [.safe, .safe], syncs: 2, pages: 4, outcomes: [.after]),
        ]
        }
    }

    /// The commit step: the first one after which the transaction can no longer be just undone.
    static func commit(_ mode: Mode) -> Int { mode == .journal ? 7 : 3 }
}

private struct CrashPointsFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var mode = CommitWalk.Mode.journal

    private static let database = TokenPalette.identifier
    private var side: Color { mode == .journal ? TokenPalette.keyword : TokenPalette.type }

    var body: some View {
        let steps = CommitWalk.steps(mode)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Mode", "Modo"), selection: $mode, options: [(.journal, lang.t("rollback journal", "journal de rollback")), (.wal, "WAL")])
            FigureSteps(notes: steps.map { note($0.action) }, pace: .milliseconds(2200)) { i in
                VStack(spacing: 12) {
                    track(steps.count, i)
                    HStack(alignment: .top, spacing: 12) {
                        file(mode == .journal ? "-journal" : "-wal", side, lit: touches(steps[i].action) == .side) { sideCells(steps[i]) }
                        file(lang.t("database", "banco"), Self.database, lit: touches(steps[i].action) == .database) { databaseCells(steps[i]) }
                    }
                    HStack(alignment: .top, spacing: 26) {
                        FigureCount(value: "\(steps[i].syncs)", name: "syncs", tint: Theme.warn)
                        FigureCount(value: "\(steps[i].pages)", name: lang.t("pages written", "páginas gravadas"))
                    }
                    crash(steps[i], steps)
                }
                .frame(maxWidth: 520 * scale.figureScale)
            }
            .id(mode)
            FigureNote(lang.t("Dashed with a **?**: written with no sync, so a crash may keep it or not.", "Tracejado com **?**: gravado sem sync, e uma queda pode ficar com ele ou não."), lines: .center)
        }
    }

    // MARK: The commit line

    /// One stroke per step: orange while a crash undoes it, green after the commit.
    private func track(_ count: Int, _ step: Int) -> some View {
        let commit = CommitWalk.commit(mode)
        return VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(1..<count, id: \.self) { n in
                    Capsule()
                        .fill(n < commit ? Theme.warn : Theme.pass)
                        .opacity(n <= step ? 0.95 : 0.22)
                        .frame(height: 7 * scale.figureScale)
                        .overlay { if n == commit { seal(reached: n <= step) } }
                }
            }
            HStack {
                FigureNote(lang.t("a crash undoes", "a queda desfaz"), color: Theme.warn)
                Spacer(minLength: 8)
                FigureNote(lang.t("a crash keeps", "a queda mantém"), color: Theme.pass)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Step \(step) of \(count - 1); the commit is step \(commit)", "Passo \(step) de \(count - 1); o commit é o passo \(commit)"))
    }

    private func seal(reached: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: reached ? "checkmark.seal.fill" : "checkmark.seal").accessibilityRemoveTraits(.isSelected)
            Text("commit")
        }
        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .bold))
        .foregroundStyle(Theme.pass)
        .fixedSize()
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(Theme.pass.opacity(0.18), in: Capsule())
        .background(Theme.panel, in: Capsule())
    }

    // MARK: The two files

    private enum File { case side, database }

    private func touches(_ action: CommitWalk.Action) -> File? {
        switch action {
        case .saveOld, .syncJournal, .count, .delete, .directory, .frame1, .frame2, .syncLog: .side
        case .page2, .page5, .copy2, .copy5, .syncDatabase: .database
        case .start: nil
        }
    }

    private func file(_ name: String, _ tint: Color, lit: Bool, @ViewBuilder cells: () -> some View) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        return VStack(spacing: 7) {
            FigureTitle(name, color: tint, mono: name.hasPrefix("-"))
            cells()
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(tint.opacity(0.06), in: shape)
        .overlay(shape.strokeBorder(tint.opacity(lit ? 0.9 : 0.2), lineWidth: lit ? 1.5 : 1))
    }

    @ViewBuilder private func sideCells(_ step: CommitWalk.Step) -> some View {
        if mode == .journal {
            cell(lang.t("page 2, old", "página 2, velha"), "Ana 100", step.side[0], side)
            cell(lang.t("page 5, old", "página 5, velha"), "Bia 50", step.side[1], side)
            cell(lang.t("header", "cabeçalho"), step.side[2] == .none ? lang.t("0 pages", "0 páginas") : lang.t("2 pages", "2 páginas"),
                 step.side[2] == .none && step.side[0] != .none ? step.side[0] : step.side[2], side)
        } else {
            cell(lang.t("frame 1, page 2", "quadro 1, página 2"), "Ana 70", step.side[0], side)
            cell(lang.t("frame 2, page 5", "quadro 2, página 5"), "Bia 80", step.side[1], side, commit: true)
        }
    }

    @ViewBuilder private func databaseCells(_ step: CommitWalk.Step) -> some View {
        page(2, old: "Ana 100", new: "Ana 70", step.database[0])
        page(5, old: "Bia 50", new: "Bia 80", step.database[1])
    }

    private func page(_ number: Int, old: String, new: String, _ held: CommitWalk.Held) -> some View {
        PageCard(lang.t("page \(number)", "página \(number)"), badge: held == .loose ? "?" : " ", tint: held == .loose ? Theme.warn : Self.database,
                 look: held == .loose ? .pending : held == .safe ? .lit : .idle) {
            value(held == .none ? old : new, held == .none ? Theme.secondary : Theme.text)
        }
    }

    private func cell(_ title: String, _ text: String, _ held: CommitWalk.Held, _ tint: Color, commit: Bool = false) -> some View {
        let unsure = held == .loose || held == .leaving
        return PageCard(title, badge: unsure ? "?" : " ", tint: unsure ? Theme.warn : tint, look: unsure ? .pending : held == .safe ? .lit : .idle) {
            HStack(spacing: 5) {
                value(text, Theme.text)
                if commit { Image(systemName: "checkmark.seal.fill").font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.pass).accessibilityLabel("commit") }
            }
        }
        // The place of what hasn't been written yet, or has already been deleted, stays reserved.
        .opacity(held == .none ? 0 : held == .leaving ? 0.6 : 1)
        .accessibilityHidden(held == .none)
    }

    private func value(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold).monospacedDigit())
            .foregroundStyle(color)
            .contentTransition(.numericText())
            .lineLimit(1)
    }

    // MARK: The crash

    private func crash(_ step: CommitWalk.Step, _ steps: [CommitWalk.Step]) -> some View {
        FigureVerdict(kind: step.outcomes == [.after] ? .good : .wait, text: outcome(step), reserving: steps.map(outcome))
    }

    private func outcome(_ step: CommitWalk.Step) -> String {
        let before = lang.t("**If the power goes now: 100 and 50.**", "**Se a luz acabar agora: 100 e 50.**")
        let after = lang.t("**If the power goes now: 70 and 80.**", "**Se a luz acabar agora: 70 e 80.**")
        return switch step.action {
        case .start, .saveOld, .syncJournal:
            lang.t("\(before) The database has not been touched.", "\(before) O banco ainda não foi tocado.")
        case .count: lang.t("\(before) The journal puts back two pages that had not changed yet.", "\(before) O journal devolve duas páginas que nem tinham mudado.")
        case .page2, .page5: lang.t("\(before) The journal puts back the two old pages.", "\(before) O journal devolve as duas páginas velhas.")
        case .syncDatabase where mode == .journal:
            lang.t("\(before) The new pages are whole, but the journal exists and puts back the old ones.", "\(before) As novas estão inteiras, mas o journal existe e devolve as velhas.")
        case .delete: lang.t("**If the power goes now: 70 and 80,** or 100 and 50 if the deletion did not reach the disk.", "**Se a luz acabar agora: 70 e 80,** ou 100 e 50 se o apagar não chegou ao disco.")
        case .directory: lang.t("\(after) There is no journal, so there is nothing to undo.", "\(after) Não há journal, e não há o que desfazer.")
        case .frame1: lang.t("\(before) The log has no commit, and is ignored.", "\(before) O log não tem commit, e é ignorado.")
        case .frame2: lang.t("**If the power goes now: 100 and 50, or 70 and 80,** whether or not both frames arrived. Never a mixture.", "**Se a luz acabar agora: 100 e 50, ou 70 e 80,** conforme os dois quadros chegaram ou não. Nunca a mistura.")
        case .syncLog: lang.t("\(after) The database is still old, and the log has the new pages.", "\(after) O banco continua velho, e o log tem as páginas novas.")
        case .copy2, .copy5: lang.t("\(after) Whatever is in the database, the log is read first.", "\(after) O que estiver no banco não importa: o log é lido antes.")
        case .syncDatabase: lang.t("\(after) Now the log and the database say the same.", "\(after) Agora o log e o banco dizem o mesmo.")
        }
    }

    private func note(_ action: CommitWalk.Action) -> String {
        switch action {
        case .start:
            mode == .journal ? lang.t("Ana has 100 on page 2, and Bia 50 on page 5. Move 30 from one to the other.", "Ana tem 100 na página 2, e Bia 50 na página 5. Passar 30 de uma para a outra.")
                : lang.t("The same transfer. The new pages go to the log, and the database is not touched.", "A mesma transferência. As páginas novas vão para o log, e o banco não é tocado.")
        case .saveOld: lang.t("Copy the two pages as they are to the `-journal` file.", "Copiar as duas páginas como estão para o arquivo `-journal`.")
        case .syncJournal: lang.t("Sync the journal: the old versions are safe.", "Sync do journal: as versões velhas estão seguras.")
        case .count: lang.t("Write in the header that there are 2 pages, and sync again. From here on the journal is worth something.", "Gravar no cabeçalho que há 2 páginas, e outro sync. Daqui em diante o journal vale.")
        case .page2: lang.t("Write the new page 2 over the old one, in the database. Ana has paid and Bia has not received.", "Gravar a página 2 nova por cima da velha, no banco. Ana já pagou e Bia não recebeu.")
        case .page5: lang.t("Write the new page 5.", "Gravar a página 5 nova.")
        case .syncDatabase:
            mode == .journal ? lang.t("Sync the database.", "Sync do banco.") : lang.t("Sync the database. Only now may the log start over.", "Sync do banco. Só agora o log pode recomeçar.")
        case .delete: lang.t("Delete the journal: this is the commit. `synchronous = FULL` does not wait for the deletion to reach the disk; `EXTRA` does.", "Apagar o journal: este é o commit. O `synchronous = FULL` não espera o apagar chegar ao disco; o `EXTRA` espera.")
        case .directory: lang.t("The system writes the directory by itself, and the deletion is on the disk.", "O sistema grava o diretório por conta própria, e o apagar está no disco.")
        case .frame1: lang.t("Append page 2 to the log, in frame 1.", "Acrescentar a página 2 ao log, no quadro 1.")
        case .frame2: lang.t("Append page 5 in frame 2, which carries the commit mark.", "Acrescentar a página 5 no quadro 2, que leva a marca do commit.")
        case .syncLog: lang.t("Sync the log: this is the commit, and the program gets its answer.", "Sync do log: este é o commit, e o programa recebe a resposta.")
        case .copy2: lang.t("Later, in a checkpoint: copy page 2 from the log to the database.", "Mais tarde, num checkpoint: copiar a página 2 do log para o banco.")
        case .copy5: lang.t("Copy page 5.", "Copiar a página 5.")
        }
    }
}
