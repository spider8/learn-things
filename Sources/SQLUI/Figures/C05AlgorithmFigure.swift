import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Os três algoritmos de join sobre os mesmos dados. Em cima as contas, embaixo os eventos na ordem do
/// arquivo e, no meio, a estrutura que o algoritmo usa: o índice, os baldes ou a lista ordenada.
struct JoinAlgorithmsFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var method = JoinAlgorithmSketch.Method.nestedLoop
    @State private var accounts = 5
    @State private var less = false
    @State private var tight = false

    var body: some View {
        let sketch = JoinAlgorithmSketch(method, accounts: accounts, less: less, tight: tight)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Algorithm", "Algoritmo"), selection: $method, options: JoinAlgorithmSketch.Method.allCases.map { ($0, name($0)) })
            FlowLayout(spacing: 14) {
                FigureMenu(lang.t("Accounts outside", "Contas de fora"), selection: $accounts, options: (1...5).map { ($0, "\($0)") })
                FigureMenu("ON", selection: $less, options: [(false, "e.conta_id = c.id"), (true, "e.conta_id < c.id")])
                FigureMenu("work_mem", selection: $tight, options: [(false, lang.t("fits everything", "cabe tudo")), (true, lang.t("fits 2 accounts", "cabem 2 contas"))])
                    .disabled(method != .hash)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if sketch.available {
                FigureSteps(notes: sketch.moves.indices.map { note(sketch, $0) }, pace: .milliseconds(1700)) { step in
                    VStack(spacing: 14) {
                        JoinAlgorithmStage(sketch: sketch, step: step)
                        counts(sketch, step)
                    }
                }
                .id("\(method) \(accounts) \(less) \(tight)")
            } else {
                FigureTile(tint: RowInk.dropped) {
                    FigureNote(refusal, color: Theme.text)
                }
            }
            reads
        }
    }

    private func name(_ method: JoinAlgorithmSketch.Method) -> String {
        switch method {
        case .nestedLoop: "Nested Loop"
        case .indexed: lang.t("Nested Loop + index", "Nested Loop + índice")
        case .hash: "Hash Join"
        case .merge: "Merge Join"
        }
    }

    private var refusal: String {
        method == .hash
            ? lang.t("**Hash Join cannot answer `<`.** Two equal values land in the same bucket, but a bucket says nothing about which values are smaller. The planner is left with Nested Loop.",
                     "**O Hash Join não responde a `<`.** Dois valores iguais caem no mesmo balde, mas o balde não diz nada sobre quais valores são menores. Resta ao planner o Nested Loop.")
            : lang.t("**PostgreSQL's Merge Join only accepts equality.** Both fingers go down once because equal keys sit side by side. With `<`, each account would need everything above it again. The planner is left with Nested Loop.",
                     "**O Merge Join do PostgreSQL só aceita igualdade.** Os dois dedos descem uma vez só porque chaves iguais ficam lado a lado. Com `<`, cada conta precisaria de novo de tudo o que ficou para cima. Resta ao planner o Nested Loop.")
    }

    // MARK: As contas

    private func counts(_ sketch: JoinAlgorithmSketch, _ step: Int) -> some View {
        let loops = method == .nestedLoop || method == .indexed ? step + 1 : 1
        return HStack(alignment: .top, spacing: 10) {
            FigureCount(value: "\(loops)", label: lang.t("loops inside", "loops dentro"), tint: RowInk.work)
            FigureCount(value: "\(sketch.reads(through: step))", label: lang.t("events read", "eventos lidos"), tint: RowInk.right)
            FigureCount(value: "\(sketch.pairs(through: step))", label: lang.t("pairs out", "pares na saída"), tint: RowInk.kept)
        }
    }

    /// O total de cada algoritmo, com as mesmas escolhas.
    private var reads: some View {
        let all = JoinAlgorithmSketch.Method.allCases.map { JoinAlgorithmSketch($0, accounts: accounts, less: less, tight: tight) }
        let most = Double(all.filter(\.available).map(\.totalReads).max() ?? 1)
        return VStack(spacing: 7) {
            FigureNote(lang.t("Events each algorithm reads in total", "Quantos eventos cada algoritmo lê no total"))
            FigureBars(bars: all.map { sketch in
                .init(id: sketch.method.rawValue, name: name(sketch.method), value: "\(sketch.totalReads)",
                      part: sketch.available ? Double(sketch.totalReads) / most : 0, tint: sketch.method == method ? RowInk.right : Theme.secondary, shown: sketch.available)
            })
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: As notas

    private func note(_ sketch: JoinAlgorithmSketch, _ step: Int) -> String {
        let move = sketch.moves[step], found = sketch.found(move).count, last = step == sketch.moves.count - 1
        let pairs = found == 0 ? lang.t("no match", "nenhum casa") : lang.many(found, "match", "matches", "casa", "casam")
        switch move {
        case .loop(let account):
            if sketch.method == .nestedLoop {
                return lang.t("Account \(account): the inner side is read **from start to end**, 8 events; \(pairs).", "Conta \(account): o lado de dentro é lido **do começo ao fim**, 8 eventos; \(pairs).")
                    + (last ? lang.t(" The plan shows `loops=\(sketch.accounts)` in the inner node.", " O plano mostra `loops=\(sketch.accounts)` no nó de dentro.") : "")
            }
            return found == 0
                ? lang.t("Account \(account): one search in the index, which finds no entry. The file is not touched.", "Conta \(account): uma busca no índice, que não acha nenhuma entrada. O arquivo nem é tocado.")
                : lang.t("Account \(account): one search in the index goes **straight to its entries**, and each one jumps to a place in the file; \(pairs).", "Conta \(account): uma busca no índice cai **direto nas entradas dela**, e cada uma salta para um ponto do arquivo; \(pairs).")
        case .build:
            return lang.t("First phase: the accounts are read once and each one goes to a bucket. In the figure the bucket is the remainder of the id divided by 4, and 1 and 5 share one. The plan shows this as `Buckets`.",
                          "Primeira fase: as contas são lidas uma vez, e cada uma vai para um balde. Na figura, o balde é o resto do id dividido por 4, e a 1 e a 5 dividem um. O plano mostra isso em `Buckets`.")
        case .probe(let position):
            let account = JoinAlgorithmSketch.file[position], together = (1...sketch.accounts).filter { sketch.place(of: $0) == sketch.place(of: account) }
            return lang.t("Event of account \(account): it goes to bucket \(sketch.place(of: account)) and compares only with ", "Evento da conta \(account): vai ao balde \(sketch.place(of: account)) e só se compara com ")
                + (together.isEmpty ? lang.t("nobody, it is empty.", "ninguém, ele está vazio.") : together.map(String.init).formatted(.list(type: .and).locale(lang.locale)) + "; \(pairs).")
                + (last ? lang.t(" The file was read **once**, in order.", " O arquivo foi lido **uma vez**, em ordem.") : "")
        case .splitAccounts:
            return lang.t("The accounts do not fit in memory. The hash also splits them into **\(sketch.batches) batches**: batch 0 stays, the others go to temporary files.",
                          "As contas não cabem na memória. O hash também as parte em **\(sketch.batches) lotes**: o lote 0 fica, os outros vão para arquivos temporários.")
        case .splitEvents:
            return lang.t("The events are split by the same hash. The ones of batch 0 are probed right away; the others wait on disk, each with its batch.", "Os eventos se partem pelo mesmo hash. Os do lote 0 são sondados na hora; os outros esperam no disco, cada um no seu lote.")
        case .batch(let batch):
            return lang.t("Batch \(batch) comes back from disk: its accounts take the memory, its events are **read a second time**; \(pairs).", "O lote \(batch) volta do disco: as contas dele ocupam a memória, e os eventos dele são **lidos pela segunda vez**; \(pairs).")
        case .sort:
            return lang.t("The two lists have to be sorted by the key. The accounts already are; the events go through a `Sort`. If they came from an index, this step would not exist.",
                          "As duas listas precisam estar na ordem da chave. As contas já estão; os eventos passam por um `Sort`. Se viessem de um índice, este passo não existiria.")
        case .advance(let account):
            return found == 0
                ? lang.t("Account \(account): the finger on the events is already past it. The account goes by without a pair.", "Conta \(account): o dedo dos eventos já passou dela. A conta segue sem par.")
                : lang.t("Account \(account): the finger on the events goes down from where it stopped; \(pairs). **It never goes back.**", "Conta \(account): o dedo dos eventos desce de onde parou; \(pairs). **Ele nunca volta.**")
        }
    }
}

private struct JoinAlgorithmStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    let sketch: JoinAlgorithmSketch
    let step: Int

    private var move: JoinAlgorithmSketch.Move { sketch.moves[step] }
    private static let box = CGSize(width: 29, height: 28)
    /// A coluna dos nomes, à esquerda das fileiras.
    private static let gutter: CGFloat = 88
    private static let bucketWidth: CGFloat = 58

    var body: some View {
        let s = scale.figureScale
        GeometryReader { area in
            let width = area.size.width - Self.gutter * s
            ZStack(alignment: .topLeading) {
                links(width, s)
                label("contas", lang.t("outer side", "lado de fora"), RowInk.left, y: 22, s: s)
                ForEach(1...5, id: \.self) { account in
                    ValueBox(text: "\(account)", tint: RowInk.left, look: look(account: account), width: Self.box.width, height: Self.box.height)
                        .position(self.account(account, width, s))
                }
                middle(width, s)
                label("eventos", lang.t("in the file", "no arquivo"), RowInk.right, y: 192, s: s)
                ForEach(JoinAlgorithmSketch.file.indices, id: \.self) { i in
                    ValueBox(text: "\(JoinAlgorithmSketch.file[i])", tint: sketch.found(move).contains(i) ? RowInk.kept : RowInk.right, look: look(event: i), width: Self.box.width, height: Self.box.height)
                        .position(slot(i, of: 8, width, y: 192, s))
                }
            }
        }
        .frame(height: 208 * s)
        .frame(maxWidth: 480 * s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Accounts 1 to \(sketch.accounts); events of accounts \(JoinAlgorithmSketch.file.map(String.init).joined(separator: ", "))", "Contas de 1 a \(sketch.accounts); eventos das contas \(JoinAlgorithmSketch.file.map(String.init).joined(separator: ", "))"))
    }

    // MARK: O meio

    @ViewBuilder private func middle(_ width: CGFloat, _ s: CGFloat) -> some View {
        switch sketch.method {
        case .nestedLoop: EmptyView()
        case .indexed: sorted(lang.t("index", "índice"), "conta_id", width, s)
        case .merge: sorted("Sort", lang.t("by key", "pela chave"), width, s)
        case .hash:
            label(sketch.batches > 1 ? lang.t("batches", "lotes") : lang.t("hash table", "tabela hash"), sketch.batches > 1 ? lang.t("one at a time", "um por vez") : lang.t("\(sketch.places) buckets", "\(sketch.places) baldes"), RowInk.key, y: 108, s: s)
            ForEach(0..<sketch.places, id: \.self) { place in
                bucket(place, s).position(slot(place, of: sketch.places, width, y: 108, s))
            }
        }
    }

    private func sorted(_ title: String, _ detail: String, _ width: CGFloat, _ s: CGFloat) -> some View {
        Group {
            label(title, detail, RowInk.key, y: 108, s: s)
            ForEach(Array(JoinAlgorithmSketch.ordered.enumerated()), id: \.element) { place, event in
                let account = JoinAlgorithmSketch.file[event], hit = sketch.found(move).contains(event)
                ValueBox(text: "\(account)", tint: RowInk.key, look: hit ? .lit : passed(account) ? .faded : .idle, width: Self.box.width, height: Self.box.height)
                    .position(slot(place, of: 8, width, y: 108, s))
            }
        }
    }

    /// Os eventos que o dedo do Merge Join já deixou para trás.
    private func passed(_ account: Int) -> Bool {
        if case .advance(let now) = move { account < now } else { false }
    }

    private func bucket(_ place: Int, _ s: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous)
        let inMemory = sketch.batches == 1 || memory == place, now = probed == place || sketch.batches > 1 && inMemory
        return HStack(spacing: 3) {
            FigureNote("\(place)")
            Rectangle().fill(RowInk.key.opacity(0.5)).frame(width: 1, height: 18 * s)
            ForEach((1...sketch.accounts).filter { sketch.place(of: $0) == place }, id: \.self) { account in
                Text("\(account)")
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .bold, design: .monospaced))
                    .foregroundStyle(RowInk.left)
            }
        }
        .frame(width: Self.bucketWidth * s, height: 32 * s)
        .background(RowInk.key.opacity(now ? 0.22 : 0.06), in: shape)
        .overlay(shape.strokeBorder(RowInk.key.opacity(now ? 0.9 : 0.45), style: StrokeStyle(lineWidth: now ? 1.5 : 1, dash: inMemory ? [] : [4, 3])))
    }

    private var probed: Int? { if case .probe(let i) = move { sketch.place(of: JoinAlgorithmSketch.file[i]) } else { nil } }
    /// O lote que está na memória.
    private var memory: Int { if case .batch(let n) = move { n } else { 0 } }

    // MARK: Os traços

    @ViewBuilder private func links(_ width: CGFloat, _ s: CGFloat) -> some View {
        switch move {
        case .loop(let account) where sketch.method == .nestedLoop:
            ForEach(JoinAlgorithmSketch.file.indices, id: \.self) { i in
                line(under(account, width, s), file(i, width, s), strong: sketch.found(move).contains(i))
            }
        case .loop(let account), .advance(let account):
            ForEach(sketch.found(move), id: \.self) { event in
                let place = JoinAlgorithmSketch.ordered.firstIndex(of: event)!
                line(under(account, width, s), slot(place, of: 8, width, y: 94, s), strong: true)
                if sketch.method == .indexed { line(slot(place, of: 8, width, y: 122, s), file(event, width, s), strong: true) }
            }
        case .sort:
            ForEach(Array(JoinAlgorithmSketch.ordered.enumerated()), id: \.element) { place, event in
                line(file(event, width, s), slot(place, of: 8, width, y: 122, s), strong: false)
            }
        case .build, .splitAccounts:
            ForEach(1...sketch.accounts, id: \.self) { account in
                line(under(account, width, s), slot(sketch.place(of: account), of: sketch.places, width, y: 92, s), strong: true)
            }
        case .probe(let event):
            line(file(event, width, s), bucketBottom(of: event, width, s), strong: true)
        case .splitEvents:
            ForEach(JoinAlgorithmSketch.file.indices, id: \.self) { line(file($0, width, s), bucketBottom(of: $0, width, s), strong: false) }
        case .batch:
            ForEach(sketch.found(move), id: \.self) { line(file($0, width, s), bucketBottom(of: $0, width, s), strong: true) }
        }
    }

    /// As pontas dos traços: a borda de baixo de uma conta, a de cima de um evento e a de baixo de um balde.
    private func under(_ account: Int, _ width: CGFloat, _ s: CGFloat) -> CGPoint { self.account(account, width, s).applying(.init(translationX: 0, y: 14 * s)) }
    private func file(_ event: Int, _ width: CGFloat, _ s: CGFloat) -> CGPoint { slot(event, of: 8, width, y: 178, s) }
    private func bucketBottom(of event: Int, _ width: CGFloat, _ s: CGFloat) -> CGPoint {
        slot(sketch.place(of: JoinAlgorithmSketch.file[event]), of: sketch.places, width, y: 124, s)
    }

    private func line(_ a: CGPoint, _ b: CGPoint, strong: Bool) -> some View {
        Segment(from: a, to: b).stroke(strong ? RowInk.kept : Theme.tertiary.opacity(0.7), style: StrokeStyle(lineWidth: strong ? 1.8 : 1, lineCap: .round))
    }

    // MARK: Os lugares

    private func slot(_ i: Int, of n: Int, _ width: CGFloat, y: CGFloat, _ s: CGFloat) -> CGPoint {
        let edge = (n == 8 ? Self.box.width : Self.bucketWidth) * s / 2
        return CGPoint(x: Self.gutter * s + edge + CGFloat(i) * (width - 2 * edge) / CGFloat(n - 1), y: y * s)
    }

    private func account(_ account: Int, _ width: CGFloat, _ s: CGFloat) -> CGPoint { slot(account - 1, of: 8, width, y: 22, s).applying(.init(translationX: (width - Self.box.width * s) / 7 * 1.5, y: 0)) }

    private func label(_ title: String, _ detail: String, _ tint: Color, y: CGFloat, s: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            FigureTitle(title, color: tint)
            FigureNote(detail)
        }
        .fixedSize()
        .frame(height: 40 * s)
        .offset(y: (y - 20) * s)
    }

    private func look(account: Int) -> RowLook {
        guard account <= sketch.accounts else { return .gone }
        switch move {
        case .loop(let now), .advance(let now): return account == now ? .lit : .idle
        case .build, .splitAccounts: return .lit
        case .probe(let event): return JoinAlgorithmSketch.file[event] == account ? .lit : .idle
        case .batch(let batch): return sketch.place(of: account) == batch ? .lit : .idle
        case .splitEvents, .sort: return .idle
        }
    }

    private func look(event: Int) -> RowLook {
        if sketch.found(move).contains(event) { return .lit }
        switch move {
        case .loop: return sketch.method == .nestedLoop ? .idle : .faded
        case .probe(let now): return event == now ? .lit : event < now ? .faded : .idle
        case .batch, .advance: return .faded
        default: return .idle
        }
    }
}
