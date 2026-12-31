/// Um texto de data e hora que entra por uma sessão, é gravado e sai por outra.
package struct InstantSketch: Sendable {
    package enum Literal: String, CaseIterable, Sendable { case minusThree = "2025-06-01 10:00-03", zulu = "2025-06-01 10:00Z", bare = "2025-06-01 10:00" }
    package enum Zone: String, CaseIterable, Sendable {
        case saoPaulo = "America/Sao_Paulo", utc = "UTC", tokyo = "Asia/Tokyo"
        /// Horas à frente do UTC em junho de 2025.
        package var hours: Int { self == .saoPaulo ? -3 : self == .tokyo ? 9 : 0 }
    }

    package let literal: Literal
    package let writer: Zone
    package let reader: Zone
    /// `timestamptz`, ou `timestamp` sem fuso.
    package let absolute: Bool

    package init(_ literal: Literal, writer: Zone, reader: Zone, absolute: Bool) {
        self.literal = literal
        self.writer = writer
        self.reader = reader
        self.absolute = absolute
    }

    /// O fuso escrito no texto, se há um.
    package var written: Int? { literal == .minusThree ? -3 : literal == .zulu ? 0 : nil }
    package var used: Int { absolute ? written ?? writer.hours : 0 }

    /// Microssegundos desde 2000-01-01 00:00: em UTC, ou no relógio de parede.
    package var micros: Int { Self.midnight + (10 - used) * Self.hour }
    private static let hour = 3_600_000_000
    /// 2025-06-01 00:00.
    private static let midnight = 802_051_200_000_000

    package static func offset(_ hours: Int) -> String { (hours < 0 ? "-" : "+") + String(abs(hours) + 100).suffix(2) }

    private static func clock(_ hour: Int) -> String {
        let day = hour < 0 ? "2025-05-31" : hour > 23 ? "2025-06-02" : "2025-06-01"
        return "\(day) \(String((hour + 24) % 24 + 100).suffix(2)):00:00"
    }

    package var utc: String { Self.clock(10 - used) }
    package var shown: String { absolute ? Self.clock(10 - used + reader.hours) + Self.offset(reader.hours) : Self.clock(10) }
}

/// Um autor, os seus posts e os comentários deles: o que um DELETE no autor faz com cada ação.
package struct ReferentialSketch: Sendable {
    package enum Action: String, CaseIterable, Sendable { case noAction = "NO ACTION", restrict = "RESTRICT", cascade = "CASCADE", setNull = "SET NULL" }
    /// Quando uma verificação acontece.
    package enum Mark: Int, CaseIterable, Sendable { case row, statement, commit }
    package struct Moment: Sendable {
        package var mark: Mark?
        package var author = true
        package var posts = true
        package var nulled = false
        package var comments = true
        /// O erro que desfez tudo.
        package var code: String?
    }

    package static let posts = [10: "Índices", 11: "MVCC"]
    package static let comments = [100: 10, 101: 10, 102: 11]

    package let post: Action
    package let comment: Action
    package let deferred: Bool

    package init(post: Action, comment: Action, deferred: Bool) {
        self.post = post
        self.comment = comment
        self.deferred = deferred
    }

    /// Uma FK sem ação com filhos sobrando: a verificação falha, no fim do comando ou no COMMIT.
    private var orphans: Bool { post == .noAction || post == .cascade && comment == .noAction }

    package var failure: (code: String, mark: Mark)? {
        post == .restrict ? ("23001", .row) : orphans ? ("23503", deferred ? .commit : .statement) : nil
    }

    package var moments: [Moment] {
        var now = Moment(), all = [now]
        now.author = false
        now.mark = .row
        if post == .restrict { return all + [Moment(mark: .row, code: "23001")] }
        all.append(now)
        if post == .cascade {
            now.posts = false
            if comment == .cascade { now.comments = false }
            all.append(now)
        } else if post == .setNull {
            now.nulled = true
            all.append(now)
        }
        for mark in [Mark.statement, .commit] {
            if let failure, failure.mark == mark { return all + [Moment(mark: mark, code: failure.code)] }
            now.mark = mark
            all.append(now)
        }
        return all
    }

    package var removed: Int { moments.last!.author ? 0 : 1 + (moments.last!.posts ? 0 : Self.posts.count) + (moments.last!.comments ? 0 : Self.comments.count) }

    package var schema: String {
        let late = deferred ? " DEFERRABLE INITIALLY DEFERRED" : ""
        return """
            CREATE TABLE author (id int PRIMARY KEY, name text);
            CREATE TABLE post (id int PRIMARY KEY, author_id int REFERENCES author ON DELETE \(post.rawValue)\(late), title text);
            CREATE TABLE comment (id int PRIMARY KEY, post_id int NOT NULL REFERENCES post ON DELETE \(comment.rawValue)\(late));
            INSERT INTO author VALUES (1, 'Ana');
            INSERT INTO post VALUES \(Self.posts.keys.sorted().map { "(\($0), 1, '\(Self.posts[$0]!)')" }.joined(separator: ", "));
            INSERT INTO comment VALUES \(Self.comments.keys.sorted().map { "(\($0), \(Self.comments[$0]!))" }.joined(separator: ", "));
            """
    }
}

/// O que cada forma de `ALTER TABLE` faz com o catálogo, com o arquivo da tabela e com o índice.
package struct AlterSketch: Sendable {
    package enum Command: CaseIterable, Sendable { case addColumn, addConstant, addNow, addRandom, widen, toBigint, check, twoSteps }
    package enum Cost: Sendable { case catalog, scan, rewrite }
    package struct Act: Sendable {
        package let sql: String
        package let cost: Cost
        /// `ACCESS EXCLUSIVE`, ou o que deixa ler e gravar enquanto a varredura roda.
        package var strong = true
    }
    package struct Moment: Sendable {
        /// Quantos comandos já começaram.
        package let begun: Int
        /// Páginas lidas do arquivo e gravadas no novo.
        package var read = 0
        package var written = 0
        package var done = true
    }

    package static let pages = 8
    package let command: Command

    package init(_ command: Command) { self.command = command }

    package var acts: [Act] {
        switch command {
        case .addColumn: [Act(sql: "ADD COLUMN origin text", cost: .catalog)]
        case .addConstant: [Act(sql: "ADD COLUMN priority int DEFAULT 0", cost: .catalog)]
        case .addNow: [Act(sql: "ADD COLUMN seen timestamptz DEFAULT now()", cost: .catalog)]
        case .addRandom: [Act(sql: "ADD COLUMN noise float8 DEFAULT random()", cost: .rewrite)]
        case .widen: [Act(sql: "ALTER COLUMN channel TYPE varchar(200)", cost: .catalog)]
        case .toBigint: [Act(sql: "ALTER COLUMN rating TYPE bigint", cost: .rewrite)]
        case .check: [Act(sql: "ADD CONSTRAINT kind_ok CHECK (type <> '')", cost: .scan)]
        case .twoSteps: [Act(sql: "ADD CONSTRAINT kind_ok CHECK (type <> '') NOT VALID", cost: .catalog), Act(sql: "VALIDATE CONSTRAINT kind_ok", cost: .scan, strong: false)]
        }
    }

    /// As colunas que a tabela precisa ter antes do comando.
    package static let setup = "ALTER TABLE events ADD COLUMN channel varchar(100), ADD COLUMN rating int"

    package var moments: [Moment] {
        var all = [Moment(begun: 0)]
        for (i, act) in acts.enumerated() {
            switch act.cost {
            case .catalog: all.append(Moment(begun: i + 1))
            case .scan: all += [Moment(begun: i + 1, read: Self.pages / 2, done: false), Moment(begun: i + 1, read: Self.pages)]
            case .rewrite: all += [Moment(begun: i + 1, read: Self.pages / 2, written: Self.pages / 2, done: false), Moment(begun: i + 1, read: Self.pages, written: Self.pages)]
            }
        }
        return all
    }

    /// O valor da coluna nova que o catálogo guarda para as linhas antigas.
    package var missing: String? { command == .addConstant ? "0" : command == .addNow ? "now()" : nil }
}
