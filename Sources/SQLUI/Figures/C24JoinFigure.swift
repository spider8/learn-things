import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Os quatro caminhos de uma junção, linha a linha numa tabela que cabe na mão, e em páginas na de verdade.
struct JoinPathFigure: View {
    private enum Part { case rows, pages }
    @Environment(\.appLanguage) private var lang
    @State private var part = Part.rows

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("What to watch", "O que ver"), selection: $part, options: [
                (.rows, lang.t("Row by row", "Linha a linha")),
                (.pages, lang.t("On the real table", "Na tabela de verdade")),
            ])
            switch part {
            case .rows: JoinRows()
            case .pages: JoinPagesChart()
            }
        }
    }
}

extension JoinPath.Way {
    var name: String {
        switch self {
        case .loop: "Nested Loop"
        case .index: "Nested Loop + index"
        case .hash: "Hash Join"
        case .merge: "Merge Join"
        }
    }

    func label(_ lang: AppLanguage) -> String { self == .index ? lang.t(name, "Nested Loop + índice") : name }
}

private struct JoinRows: View {
    @Environment(\.appLanguage) private var lang
    @State private var way = JoinPath.Way.loop
    @State private var repeated = false

    var body: some View {
        let path = JoinPath(way, repeated: repeated)
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Algorithm", "Algoritmo"), selection: $way, options: JoinPath.Way.allCases.map { ($0, $0.label(lang)) })
                FigurePicker(label: lang.t("Accounts", "Contas"), selection: $repeated, options: [
                    (false, lang.t("each one once", "cada uma uma vez")), (true, lang.t("account 3 twice", "a conta 3 duas vezes")),
                ])
            }
            FigureSteps(notes: path.steps.indices.map { note(path, $0) }, pace: .milliseconds(1900)) { step in
                VStack(spacing: 12) {
                    JoinStage(path: path, step: step)
                    tally(path, step)
                }
            }
            .id("\(way) \(repeated)")
        }
    }

    private func tally(_ path: JoinPath, _ step: Int) -> some View {
        FlowLayout(spacing: 8) {
            ValueChip(name: lang.t("events read", "eventos lidos"), value: "\(path.reads(through: step))", tint: TokenPalette.type)
            switch path.way {
            case .index: ValueChip(name: lang.t("index searches", "buscas no índice"), value: "\(max(step, 0))", tint: TokenPalette.keyword)
            case .hash: ValueChip(name: lang.t("accounts in memory", "contas na memória"), value: "\(step > 0 ? path.accounts.count : 0)", tint: TokenPalette.keyword)
            case .loop, .merge: EmptyView()
            }
            ValueChip(name: lang.t("pairs", "pares"), value: "\(path.pairs(through: step))", tint: Theme.pass)
        }
    }

    private func note(_ path: JoinPath, _ i: Int) -> String {
        let step = path.steps[i], last = i == path.steps.count - 1
        switch step.kind {
        case .start:
            return lang.t("Accounts on the left, events on the right in file order. Each event says which account it belongs to.",
                          "As contas à esquerda, os eventos à direita na ordem do arquivo. Cada evento diz de que conta ele é.")
        case .build:
            return lang.t("**Build**: the accounts go into a hash table in memory. The bucket is the last two bits of `hashint4(id)`, and two accounts may share one.",
                          "**Build**: as contas entram numa tabela hash na memória. O balde são os dois últimos bits de `hashint4(id)`, e duas contas podem cair no mesmo.")
        case .sort:
            return lang.t("The events are put in account order. If they came from an index on `conta_id`, this step wouldn't exist.",
                          "Os eventos são postos em ordem de conta. Se viessem de um índice em `conta_id`, esta etapa não existiria.")
        case .row: break
        }
        if let event = step.probe {
            let mates = Set(path.accounts.filter { JoinPath.bucket($0) == step.bucket }).sorted().map(String.init).joined(separator: lang.t(" and ", " e "))
            let found = step.pairs.count == 1 ? lang.t("one pair", "um par") : lang.t("\(step.pairs.count) pairs", "\(step.pairs.count) pares")
            return lang.t("**Probe**: event \(event.id) belongs to account \(event.account). It goes straight to bucket \(step.bucket!), looks at \(mates) and leaves with \(found).",
                          "**Probe**: o evento \(event.id) é da conta \(event.account). Vai direto ao balde \(step.bucket!), olha \(mates) e sai com \(found).")
                + (last ? lang.t(" Each side was read once.", " Cada lado foi lido uma vez só.") : "")
        }
        let account = path.accounts[step.account!], found = step.pairs.count
        let total = path.reads(through: i)
        switch path.way {
        case .loop:
            let what = found == 0 ? lang.t("none is its own. The reading was paid for all the same", "nenhum é dela. A leitura foi paga do mesmo jeito")
                : found == 1 ? lang.t("one is its own", "um é dela") : lang.t("\(found) are its own", "\(found) são dela")
            return lang.t("Account **\(account)**: reads the eight events, and \(what).", "Conta **\(account)**: lê os oito eventos, e \(what).")
                + (last ? lang.t(" That makes \(total) reads, and `loops=\(path.accounts.count)` on the inner side.", " Foram \(total) leituras, e `loops=\(path.accounts.count)` no lado de dentro.") : "")
        case .index:
            let what = found == 0 ? lang.t("finds no entry, and no event is read", "não acha entrada nenhuma, e nenhum evento é lido")
                : found == 1 ? lang.t("finds one entry, and one event is read", "acha uma entrada, e um evento é lido")
                : lang.t("finds \(found) entries, and only those events are read", "acha \(found) entradas, e só esses eventos são lidos")
            return lang.t("Account **\(account)**: one search in the index \(what).", "Conta **\(account)**: uma busca no índice \(what).")
                + (last ? lang.t(" With few accounts outside, nothing beats this.", " Com poucas contas de fora, nada ganha disso.") : "")
        default:
            if step.rewound {
                return lang.t("The other row of account 3: the finger on the right goes **back** to the start of the group and reads the same \(found) events. 2 × \(found) = \(2 * found) pairs.",
                              "A outra linha da conta 3: o dedo da direita **volta** ao começo do grupo e lê os mesmos \(found) eventos. 2 × \(found) = \(2 * found) pares.")
            }
            let what = found == 0 ? lang.t("the finger on the right is already past it, so it stays put", "o dedo da direita já passou dela, e não anda")
                : found == 1 ? lang.t("the finger on the right goes down one event", "o dedo da direita desce um evento")
                : lang.t("the finger on the right goes down \(found) events", "o dedo da direita desce \(found) eventos")
            return lang.t("Account **\(account)**: \(what).", "Conta **\(account)**: \(what).")
                + (last ? repeated ? lang.t(" It went back only where both sides repeat.", " Ele só voltou onde os dois lados se repetem.") : lang.t(" It never went back.", " Ele nunca voltou.") : "")
        }
    }
}

/// As duas tabelas, o que fica entre elas e os fios de cada par.
private struct JoinStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let path: JoinPath
    let step: Int

    private var k: CGFloat { scale.figureScale }
    private var now: JoinPath.Step { path.steps[step] }
    private static let account = TokenPalette.identifier, event = TokenPalette.type, middle = TokenPalette.keyword

    var body: some View {
        GeometryReader { proxy in
            let width = min(proxy.size.width, 470 * k)
            ZStack(alignment: .topLeading) { drawing(width) }
                .frame(width: width, height: height, alignment: .topLeading)
                .frame(maxWidth: .infinity)
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private var pitch: CGFloat { 25 * k }
    private var top: CGFloat { 38 * k }
    private var height: CGFloat { top + 8 * pitch }

    @ViewBuilder private func drawing(_ width: CGFloat) -> some View {
        let cell = 86 * k, left = CGRect(x: 0, y: top, width: cell, height: 21 * k), right = left.offsetBy(dx: width - cell, dy: 0)
        let center = left.offsetBy(dx: (width - cell) / 2, dy: 0)
        head(lang.t("accounts", "contas"), roles.0, Self.account, left)
        head(lang.t("events", "eventos"), roles.1, Self.event, right)
        if path.way == .index { head(lang.t("index", "índice"), "conta_id", Self.middle, center) }
        if path.way == .hash { head(lang.t("hash table", "tabela hash"), lang.t("4 buckets", "4 baldes"), Self.middle, center) }
        ties(left, center, right)
        if path.way == .hash { buckets(center) }
        ForEach(Array(path.accounts.enumerated()), id: \.offset) { i, account in
            let stored = path.way == .hash && step > 0
            SceneCell(text: "\(lang.t("account", "conta")) \(account)", tint: Self.account, look: stored ? .ghost : now.account == i ? .lit : .plain)
                .framed(row(left, accountRow(i)))
            if path.way == .hash {
                // A conta copiada para o balde sai de cima da linha dela.
                SceneCell(text: "\(account)", tint: Self.account, look: now.pairs.contains { $0.account == i } ? .lit : .plain)
                    .framed(stored ? inBucket(i, center) : row(left, accountRow(i)))
                    .opacity(stored ? 1 : 0)
            }
        }
        if path.way == .index {
            ForEach(Array(JoinPath.sorted.enumerated()), id: \.element.id) { i, event in
                SceneCell(text: "\(event.account) → \(event.id)", tint: Self.middle, look: now.read.contains(event) ? .lit : .plain)
                    .framed(row(center, i))
            }
        }
        ForEach(JoinPath.events) { event in
            let place = row(right, eventRow(event)), found = now.pairs.contains { $0.event == event }, times = path.reads(of: event, through: step)
            SceneCell(text: "\(event.id): \(lang.t("acc.", "conta")) \(event.account)", tint: Self.event, look: found || now.probe == event ? .lit : .plain)
                .overlay { if now.read.contains(event), !found { RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(Theme.warn.opacity(0.7)) } }
                .framed(place)
            Text(verbatim: times > 0 ? "×\(times)" : "")
                .font(.system(size: max(10 * k, Theme.minimumSize), weight: .semibold).monospacedDigit())
                .foregroundStyle(now.read.contains(event) ? Theme.warn : Theme.tertiary)
                .framed(CGRect(x: place.minX - 24 * k, y: place.minY, width: 20 * k, height: place.height), alignment: .trailing)
                .contentTransition(.numericText())
        }
        if path.way == .merge, step > 1 { fingers(left, right) }
    }

    private var roles: (String, String) {
        switch path.way {
        case .loop, .index: (lang.t("outer side", "lado de fora"), lang.t("inner side", "lado de dentro"))
        case .hash: ("build", "probe")
        case .merge: (lang.t("in order", "em ordem"), step == 0 ? lang.t("file order", "ordem do arquivo") : lang.t("in order", "em ordem"))
        }
    }

    private func head(_ title: String, _ role: String, _ tint: Color, _ column: CGRect) -> some View {
        VStack(spacing: 0) {
            Text(title).font(.system(size: max(12 * k, Theme.minimumSize), weight: .semibold)).foregroundStyle(tint)
            Text(role).font(.system(size: max(10.5 * k, Theme.minimumSize))).foregroundStyle(Theme.secondary)
        }
        .fixedSize()
        .framed(CGRect(x: column.minX, y: 0, width: column.width, height: 32 * k))
    }

    // MARK: Os lugares

    private func row(_ column: CGRect, _ i: Int) -> CGRect { column.offsetBy(dx: 0, dy: CGFloat(i) * pitch) }
    /// As contas ficam no meio da altura dos eventos.
    private func accountRow(_ i: Int) -> Int { i + 1 }
    private func eventRow(_ event: JoinPath.Event) -> Int {
        path.way == .merge && step > 0 ? JoinPath.sorted.firstIndex(of: event)! : event.id - 1
    }

    private func bucket(_ b: Int, _ column: CGRect) -> CGRect { CGRect(x: column.minX, y: top + CGFloat(b) * 2 * pitch, width: column.width, height: 2 * pitch - 5 * k) }
    private func inBucket(_ i: Int, _ column: CGRect) -> CGRect {
        let b = JoinPath.bucket(path.accounts[i]), mates = path.accounts.indices.filter { JoinPath.bucket(path.accounts[$0]) == b }
        let box = bucket(b, column), n = CGFloat(mates.firstIndex(of: i)!)
        return CGRect(x: box.minX + (5 + n * 26) * k, y: box.maxY - 25 * k, width: 23 * k, height: 20 * k)
    }

    // MARK: Os fios

    private func buckets(_ column: CGRect) -> some View {
        ForEach(0..<JoinPath.buckets, id: \.self) { b in
            let lit = now.bucket == b, shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
            shape.fill(Self.middle.opacity(lit ? 0.18 : 0.05))
                .strokeBorder(Self.middle.opacity(lit ? 1 : 0.45), lineWidth: lit ? 1.75 : 1)
                .overlay(alignment: .topLeading) {
                    Text(verbatim: "\(b) · …" + ["00", "01", "10", "11"][b])
                        .font(.system(size: max(10 * k, Theme.minimumSize), design: .monospaced))
                        .foregroundStyle(lit ? Self.middle : Theme.secondary)
                        .padding(.leading, 6 * k).padding(.top, 2 * k)
                }
                .framed(bucket(b, column))
        }
    }

    @ViewBuilder private func ties(_ left: CGRect, _ center: CGRect, _ right: CGRect) -> some View {
        let strong = StrokeStyle(lineWidth: 2, lineCap: .round)
        if let i = now.account {
            let from = row(left, accountRow(i))
            ForEach(now.pairs, id: \.self) { pair in
                let to = row(right, eventRow(pair.event))
                if path.way == .index {
                    let entry = row(center, JoinPath.sorted.firstIndex(of: pair.event)!)
                    Tie(from: CGPoint(x: from.maxX, y: from.midY), to: CGPoint(x: entry.minX, y: entry.midY), sideways: true).stroke(Self.middle, style: strong).transition(.opacity)
                    Tie(from: CGPoint(x: entry.maxX, y: entry.midY), to: CGPoint(x: to.minX - 22 * k, y: to.midY), sideways: true).stroke(Self.event, style: strong).transition(.opacity)
                } else {
                    Tie(from: CGPoint(x: from.maxX + (path.way == .merge ? 20 * k : 0), y: from.midY), to: CGPoint(x: to.minX - (path.way == .merge ? 42 : 22) * k, y: to.midY), sideways: true)
                        .stroke(Theme.pass, style: strong).transition(.opacity)
                }
            }
        }
        if let event = now.probe, let b = now.bucket {
            let from = row(right, eventRow(event)), to = bucket(b, center)
            Tie(from: CGPoint(x: from.minX - 22 * k, y: from.midY), to: CGPoint(x: to.maxX, y: to.midY), sideways: true).stroke(Self.event, style: strong).transition(.opacity)
        }
    }

    /// Os dois dedos do merge: o da direita para no último evento lido.
    @ViewBuilder private func fingers(_ left: CGRect, _ right: CGRect) -> some View {
        let account = row(left, accountRow(now.account ?? 0))
        let past = path.steps.prefix(step + 1).flatMap(\.read).last.map(eventRow) ?? 0
        let place = row(right, past)
        finger("arrowtriangle.left.fill").framed(CGRect(x: account.maxX + 3 * k, y: account.minY, width: 14 * k, height: account.height))
        finger("arrowtriangle.right.fill").framed(CGRect(x: place.minX - 40 * k, y: place.minY, width: 14 * k, height: place.height))
    }

    private func finger(_ symbol: String) -> some View {
        Image(systemName: symbol).font(.system(size: 11 * k)).foregroundStyle(Theme.warn)
    }

    private var spoken: String {
        let accounts = path.accounts.map(String.init).joined(separator: ", ")
        let events = (path.way == .merge && step > 0 ? JoinPath.sorted : JoinPath.events).map { "\($0.id): \($0.account)" }.joined(separator: ", ")
        let pairs = now.pairs.map { lang.t("account \(path.accounts[$0.account]) with event \($0.event.id)", "conta \(path.accounts[$0.account]) com evento \($0.event.id)") }.joined(separator: ", ")
        return lang.t("Accounts \(accounts). Events and their accounts: \(events). ", "Contas \(accounts). Eventos e suas contas: \(events). ")
            + (pairs.isEmpty ? "" : lang.t("Pairs of this step: \(pairs).", "Pares deste passo: \(pairs)."))
    }
}

private struct JoinPagesChart: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var stop = 2

    private static let ways = [JoinPath.Way.index, .hash, .merge]

    var body: some View {
        let now = JoinPages.measured[stop], notes = JoinPages.measured.indices.map(note)
        VStack(spacing: 16) {
            StopSlider(name: lang.t("Customers on the outer side", "Clientes do lado de fora"), value: Numbers.integer(now.clients, language: lang), stop: $stop, count: JoinPages.measured.count)
            VStack(spacing: 12) {
                ForEach(Self.ways, id: \.self) { way in bar(way, now) }
                FigureNote(lang.t("Pages touched. The ruler is logarithmic: each mark is 10 times the one before it.", "Páginas tocadas. A régua é logarítmica: cada marca vale 10 vezes a anterior."), lines: .center)
            }
            .frame(maxWidth: 560)
            .animation(still ? nil : .smooth(duration: 0.35), value: stop)
            FigureNote(notes[stop], color: Theme.text, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
    }

    private func bar(_ way: JoinPath.Way, _ now: JoinPages) -> some View {
        let pages = now.pages(way), chosen = now.chosen == way
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                FigureTitle(way.label(lang), color: chosen ? Theme.pass : Theme.text)
                if chosen {
                    Text(lang.t("the planner's choice", "o planner escolhe"))
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .foregroundStyle(Theme.pass)
                        .padding(.horizontal, 6).padding(.vertical, 1.5)
                        .background(Theme.pass.opacity(0.14), in: Capsule())
                }
                Spacer(minLength: 4)
                Text(verbatim: Numbers.integer(pages, language: lang))
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold, design: .monospaced))
                    .contentTransition(.numericText())
            }
            GeometryReader { proxy in
                let unit = proxy.size.width / 5.3
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(Theme.fill)
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill((chosen ? Theme.pass : TokenPalette.identifier).opacity(chosen ? 0.75 : 0.45))
                        .frame(width: unit * log10(CGFloat(pages)))
                    ForEach(1..<6, id: \.self) { i in
                        Rectangle().fill(Theme.panel).frame(width: 1.5).offset(x: unit * CGFloat(i))
                    }
                }
            }
            .frame(height: 14 * scale.figureScale)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(way.label(lang))
        .accessibilityValue(lang.t("\(pages) pages", "\(pages) páginas") + (chosen ? lang.t(", the planner's choice", ", o planner escolhe") : ""))
    }

    private func note(_ i: Int) -> String {
        let now = JoinPages.measured[i], clients = Numbers.integer(now.clients, language: lang)
        switch now.clients {
        case 1: return lang.t("One customer: two searches down an index and a few pages. The Hash Join has to read all 1,274 pages of `ped` to find 12 orders.",
                              "Um cliente: a descida do índice e algumas páginas. O Hash Join tem de ler as 1.274 páginas de `ped` para achar 12 pedidos.")
        case 11: return lang.t("120 orders in 116 different pages: nearly every order costs a page, on top of the way down the index.",
                               "120 pedidos em 116 páginas diferentes: quase cada pedido custa uma página, fora a descida do índice.")
        case 100: return lang.t("Here the three meet. The 1,096 orders are spread over 749 pages, and with the searches in the index the bill is the same as reading the whole table.",
                                "Aqui os três se encontram. Os 1.096 pedidos estão espalhados por 749 páginas, e com as buscas no índice a conta dá o mesmo que ler a tabela inteira.")
        case 500: return lang.t("The Hash Join didn't move: it reads each table once, whatever comes from outside. The other two touch 1,256 of the 1,274 pages, and return to the same one again and again.",
                                "O Hash Join não saiu do lugar: lê cada tabela uma vez, venha o que vier de fora. Os outros dois tocam 1.256 das 1.274 páginas, e voltam à mesma várias vezes.")
        default: return lang.t("With \(clients) customers, the index path touches \(now.index / now.hash) times as many pages. In memory each one is cheap; on disk, each one may be a read.",
                               "Com \(clients) clientes, o caminho do índice toca \(now.index / now.hash) vezes mais páginas. Na memória cada uma sai barata; no disco, cada uma pode ser uma leitura.")
        }
    }
}
