import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// The leader key that expires and who accepts writes at each second.
struct LeaseFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var lease = LeaderLease()
    @State private var width: CGFloat = 560

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("What fails", "O que falha"), selection: $lease.trouble, options: [
                    (.isolated, lang.t("node A is cut off", "o nó A fica isolado")), (.noQuorum, lang.t("etcd loses its majority", "o etcd perde a maioria")),
                ])
                FigurePicker(label: lang.t("The agent on node A", "O agente no nó A"), selection: $lease.guardian, options: [
                    (.patroni, lang.t("Patroni steps down", "o Patroni rebaixa")), (.hung, lang.t("Patroni hung", "o Patroni travou")),
                    (.hungWithWatchdog, lang.t("hung, with watchdog", "travou, com watchdog")),
                ])
                FigurePicker(label: "retry_timeout", selection: $lease.retryTimeout, options: [(10, "retry_timeout = 10"), (25, "retry_timeout = 25")])
                FlagChip(name: "synchronous_mode", isOn: $lease.synchronous, tint: TokenPalette.keyword)
            }
            StopSlider(name: lang.t("the failure comes", "a falha vem"), value: lang.t("\(lease.cut) s after the last renewal", "\(lease.cut) s depois da última renovação"),
                       stop: Binding { lease.cut - 1 } set: { lease.cut = $0 + 1 }, count: 9)
            chart
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("nobody writes for", "ninguém grava por"), value: seconds(lease.nobody), tint: Theme.warn)
                ValueChip(name: lang.t("two primaries for", "dois primários por"), value: seconds(lease.both), tint: lease.both == nil ? Theme.pass : Theme.fail)
                ValueChip(name: lang.t("rows lost, at 10/s", "linhas perdidas, a 10/s"), value: "\(lease.lostRows)", tint: lease.lostRows == 0 ? Theme.pass : Theme.fail)
            }
            FigureNote(note, reserving: [Self.brokenRule(lang), Self.quorum(lang), Self.normal(lang, 20), Self.waiting(lang, 27), Self.waitingWithTwo(lang)], lines: .center)
                .frame(maxWidth: 560 * k)
        }
        .animation(.snappy(duration: 0.3), value: lease)
    }

    private func seconds(_ range: Range<Int>?) -> String {
        guard let range else { return "0 s" }
        return range.upperBound == LeaderLease.horizon ? lang.t("\(range.count) s and counting", "\(range.count) s e contando") : "\(range.count) s"
    }

    // MARK: The chart

    private func x(_ second: Int) -> CGFloat { CGFloat(second) / CGFloat(LeaderLease.horizon) * width }

    private var chart: some View {
        let title = 17 * k, bar = 24 * k, pitch = title + bar + 8 * k, bottom = 3 * pitch
        return ZStack(alignment: .topLeading) {
            if let range = lease.nobody { band(range, Theme.warn, bottom) }
            if let range = lease.both { band(range, Theme.fail, bottom) }
            row(0, lang.t("leader key in etcd", "chave de líder no etcd"), TokenPalette.keyword, 0..<LeaderLease.ttl, lang.t("held by A", "com A"), pitch, title, bar)
            row(1, lang.t("node A accepts writes", "nó A aceita escrita"), TokenPalette.identifier, 0..<lease.oldConfirms, lease.waitsForReplica ? "" : oldText, pitch, title, bar)
            if lease.waitsForReplica {
                RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(TokenPalette.identifier.opacity(0.8), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .overlay {
                        ViewThatFits(in: .horizontal) {
                            barText(lang.t("COMMIT waits", "COMMIT espera"))
                            barText(lang.t("waits", "espera"))
                        }.padding(.horizontal, 4)
                    }
                    .framed(CGRect(x: x(lease.oldConfirms), y: pitch + title, width: x(lease.oldStops) - x(lease.oldConfirms), height: bar))
            }
            row(2, lang.t("node B accepts writes", "nó B aceita escrita"), TokenPalette.type, lease.newStarts.map { $0..<LeaderLease.horizon }, lang.t("promoted", "promovido"), pitch, title, bar)
            // Only inside the bands: between them it would cross the names.
            Path { path in
                for i in 0..<3 {
                    path.move(to: CGPoint(x: x(lease.cut), y: CGFloat(i) * pitch + title))
                    path.addLine(to: CGPoint(x: x(lease.cut), y: CGFloat(i) * pitch + title + bar))
                }
            }
            .stroke(Theme.fail, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
            ForEach(Array(stride(from: 0, through: LeaderLease.horizon, by: 10)), id: \.self) { second in
                Text(verbatim: "\(second) s")
                    .font(.system(size: max(10.5 * k, Theme.minimumSize), design: .monospaced))
                    .foregroundStyle(Theme.secondary)
                    .fixedSize()
                    .position(x: min(max(x(second), 12 * k), width - 14 * k), y: bottom + 8 * k)
            }
        }
        .frame(maxWidth: 640)
        .frame(height: bottom + 18 * k)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Who accepts writes over 50 seconds", "Quem aceita escrita ao longo de 50 segundos"))
        .accessibilityValue(spoken)
    }

    private var spoken: String {
        let other = lang.t("node B \(lease.newStarts.map { "from \($0) s" } ?? "never")", "nó B \(lease.newStarts.map { "a partir de \($0) s" } ?? "nunca")")
        guard lease.waitsForReplica else { return lang.t("Node A until \(lease.oldStops) s, \(other)", "Nó A até \(lease.oldStops) s, \(other)") }
        return lang.t("Node A until \(lease.oldConfirms) s, and then each COMMIT waits until \(lease.oldStops) s, \(other)",
                      "Nó A até \(lease.oldConfirms) s, e daí cada COMMIT espera até \(lease.oldStops) s, \(other)")
    }

    private func band(_ range: Range<Int>, _ tint: Color, _ height: CGFloat) -> some View {
        Rectangle().fill(tint.opacity(0.13)).framed(CGRect(x: x(range.lowerBound), y: 0, width: x(range.upperBound) - x(range.lowerBound), height: height))
    }

    private func barText(_ text: String) -> some View {
        Text(text).font(.system(size: max(11 * k, Theme.minimumSize), weight: .medium)).foregroundStyle(Theme.text).lineLimit(1)
    }

    private var oldText: String {
        switch lease.guardian {
        case .patroni: lang.t("steps down", "rebaixa")
        case .hung: lang.t("nothing stops it", "nada o para")
        case .hungWithWatchdog: lang.t("the machine restarts", "a máquina reinicia")
        }
    }

    @ViewBuilder private func row(_ i: Int, _ name: String, _ tint: Color, _ range: Range<Int>?, _ text: String, _ pitch: CGFloat, _ title: CGFloat, _ bar: CGFloat) -> some View {
        let y = CGFloat(i) * pitch, shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        Text(name)
            .font(.system(size: max(11.5 * k, Theme.minimumSize), weight: .semibold)).foregroundStyle(tint)
            .framed(CGRect(x: 0, y: y, width: width, height: title), alignment: .leading)
        shape.fill(Theme.fill.opacity(0.5)).framed(CGRect(x: 0, y: y + title, width: width, height: bar))
        if let range {
            shape.fill(tint.opacity(0.3)).overlay(shape.strokeBorder(tint.opacity(0.8)))
                .overlay(alignment: .trailing) {
                    barText(text).padding(.trailing, 6)
                }
                .framed(CGRect(x: x(range.lowerBound), y: y + title, width: x(range.upperBound) - x(range.lowerBound), height: bar))
        }
    }

    // MARK: As notas

    private var note: String {
        if lease.trouble == .noQuorum {
            return lease.guardian == .hung
                ? lang.t("Nobody can take the key without a majority, so node B isn't promoted. This time the hung agent did no harm, by luck.",
                         "Sem maioria ninguém pega a chave, e o nó B não é promovido. Desta vez o agente travado não fez mal, por sorte.")
                : Self.quorum(lang)
        }
        if lease.waitsForReplica {
            return lease.both == nil ? Self.waiting(lang, lease.nobody?.count ?? 0) : Self.waitingWithTwo(lang)
        }
        if lease.guardian == .hung {
            return lang.t("The key expired and B was promoted, but nobody told PostgreSQL on A to stop. **Split brain**: whoever still reaches A writes to a history that will be thrown away.",
                          "A chave venceu e B foi promovido, mas ninguém mandou o PostgreSQL do A parar. **Split brain**: quem ainda alcança o A grava numa história que vai ser descartada.")
        }
        if lease.guardian == .hungWithWatchdog {
            return lang.t("Without a sign of life from Patroni, the watchdog restarts the machine 5 s before the key expires. It doesn't depend on any process on A answering.",
                          "Sem sinal de vida do Patroni, o watchdog reinicia a máquina 5 s antes de a chave vencer. Ele não depende de nenhum processo do A responder.")
        }
        return lease.respectsRule ? Self.normal(lang, lease.oldStops) : Self.brokenRule(lang)
    }

    private static func waiting(_ lang: AppLanguage, _ seconds: Int) -> String {
        lang.t("From the failure on, every COMMIT on A waits for the replica, and without etcd Patroni can't take it off the list. Losing no confirmed row costs **\(seconds) s** in which nobody confirms anything.",
               "Desde a falha, cada COMMIT no A espera a réplica, e sem o etcd o Patroni não pode tirá-la da lista. Não perder nenhuma linha confirmada custa **\(seconds) s** em que ninguém confirma nada.")
    }
    private static func waitingWithTwo(_ lang: AppLanguage) -> String {
        lang.t("There are **two primaries**, and whoever reads from A sees old data. But A hasn't confirmed any COMMIT since the failure, because each one waits for the replica: nothing that was confirmed is thrown away.",
               "Há **dois primários**, e quem lê do A vê dados velhos. Mas o A não confirma nenhum COMMIT desde a falha, porque cada um espera a réplica: nada do que foi confirmado é descartado.")
    }
    private static func normal(_ lang: AppLanguage, _ stops: Int) -> String {
        lang.t("At 10 s A fails to renew, tries for `retry_timeout` and steps down at \(stops) s. The key expires only at 30 s. The seconds with **nobody** are the price of never having two.",
               "Aos 10 s o A não consegue renovar, tenta por `retry_timeout` e se rebaixa aos \(stops) s. A chave só vence aos 30 s. Os segundos **sem ninguém** são o preço de nunca haver dois.")
    }
    private static func brokenRule(_ lang: AppLanguage) -> String {
        lang.t("10 + 2 × 25 is more than the `ttl` of 30. A is still trying when the key expires, and B is promoted: **two primaries**. The rule in the documentation exists to prevent this.",
               "10 + 2 × 25 passa do `ttl` de 30. O A ainda está tentando quando a chave vence, e B é promovido: **dois primários**. A regra da documentação existe para impedir isso.")
    }
    private static func quorum(_ lang: AppLanguage) -> String {
        lang.t("PostgreSQL is healthy on every node, and even so the cluster stops accepting writes. With 2 members in etcd, losing one is enough; with 3, it takes two.",
               "O PostgreSQL está bem em todos os nós, e mesmo assim o cluster para de aceitar escrita. Com 2 membros no etcd, basta perder um; com 3, é preciso perder dois.")
    }
}
