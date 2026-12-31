import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// A week of backups and archived WAL, and the instant you want to return to.
struct RecoveryFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var plan = Recovery()
    @State private var width: CGFloat = 600

    private var k: CGFloat { scale.figureScale }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Base backup", "Backup base"), selection: $plan.backupEvery, options: [(7, lang.t("weekly backup", "backup semanal")), (1, lang.t("daily backup", "backup diário"))])
                FlagChip(name: lang.t("the WAL of day 5 is missing", "o WAL do dia 5 sumiu"), isOn: Binding { plan.missingDay != nil } set: { plan.missingDay = $0 ? 4 : nil }, tint: Theme.fail)
            }
            StopSlider(name: lang.t("target:", "alvo:"), value: targetName, stop: Binding { Recovery.targets.firstIndex(of: plan.target) ?? 0 } set: { plan.target = Recovery.targets[$0] }, count: Recovery.targets.count)
            week
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("copy 2 TB", "copiar 2 TB"), value: hours(plan.copyHours), tint: TokenPalette.identifier)
                ValueChip(name: lang.t("replay the WAL", "reaplicar o WAL"), value: hours(plan.replayHours), tint: TokenPalette.type)
                ValueChip(name: "RTO", value: hours(plan.copyHours + plan.replayHours), tint: Theme.text)
            }
            FigureNote(note, reserving: [weekly, Self.after(lang), Self.missing(lang)], lines: .center).frame(maxWidth: 560 * k)
        }
        .animation(.snappy(duration: 0.35), value: plan)
    }

    private func hours(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(1)).locale(Locale(identifier: lang.t("en_US", "pt_BR")))) + " h" }

    private var targetName: String {
        switch plan.target {
        case 1: lang.t("15:11, 1 min after the accident", "15h11, 1 min depois do acidente")
        case -1: lang.t("15:09, 1 min before the accident", "15h09, 1 min antes do acidente")
        case -60: lang.t("1 h before", "1 h antes")
        case -12 * 60: lang.t("12 h before", "12 h antes")
        case -Recovery.day - 60: lang.t("1 day and 1 h before", "1 dia e 1 h antes")
        default: lang.t("\(-plan.target / Recovery.day) days before", "\(-plan.target / Recovery.day) dias antes")
        }
    }

    // MARK: The week

    /// A margin is left after the accident, where the lightning bolt and the new timeline fit.
    private func x(_ minute: Int) -> CGFloat { 12 * k + CGFloat(minute) / CGFloat(Recovery.accident) * (width - 74 * k) }

    private var week: some View {
        let label = 16 * k, bar = 26 * k, backup = label + 2, wal = backup + 30 * k, next = wal + bar + 12 * k, total = next + bar + label
        return ZStack(alignment: .topLeading) {
            name(lang.t("base backups", "backups base"), y: 0, TokenPalette.identifier)
            ForEach(0..<7, id: \.self) { day in
                let on = plan.backups.contains(day * Recovery.day), used = plan.start == day * Recovery.day
                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(TokenPalette.identifier.opacity(used ? 0.75 : 0.22))
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(TokenPalette.identifier.opacity(used ? 1 : 0.5)))
                    .framed(CGRect(x: x(day * Recovery.day) - 9 * k, y: backup + 3, width: 18 * k, height: 18 * k))
                    .opacity(on ? 1 : 0)
                brick(day, y: wal, height: bar)
            }
            Rectangle().fill(TokenPalette.type.opacity(0.55))
                .framed(CGRect(x: x(plan.start), y: wal, width: max(0, x(min(plan.reached, Recovery.accident)) - x(plan.start)), height: bar))
            ForEach(0..<7, id: \.self) { day in
                Text(lang.t("day \(day + 1)", "dia \(day + 1)")).font(.system(size: max(10.5 * k, Theme.minimumSize), weight: .medium))
                    .foregroundStyle(Theme.text).lineLimit(1).minimumScaleFactor(0.95)
                    .framed(CGRect(x: x(day * Recovery.day), y: wal, width: x(Recovery.day) - x(0), height: bar))
            }
            Path { path in
                path.move(to: CGPoint(x: x(Recovery.accident), y: label)); path.addLine(to: CGPoint(x: x(Recovery.accident), y: wal + bar))
            }
            .stroke(Theme.fail, lineWidth: 2)
            VStack(spacing: 0) {
                Image(systemName: "bolt.fill")
                Text(verbatim: "15:10")
            }
            .font(.system(size: max(10.5 * k, Theme.minimumSize), weight: .semibold)).foregroundStyle(Theme.fail).fixedSize()
            .position(x: x(Recovery.accident) + 24 * k, y: wal + bar / 2)
            Tie(from: CGPoint(x: x(plan.reached), y: wal + bar), to: CGPoint(x: x(plan.reached) + 14 * k, y: next + bar / 2)).stroke(TokenPalette.keyword, lineWidth: 2)
            RoundedRectangle(cornerRadius: 4, style: .continuous).fill(TokenPalette.keyword.opacity(0.35))
                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).strokeBorder(TokenPalette.keyword))
                .framed(CGRect(x: x(plan.reached) + 14 * k, y: next, width: max(20 * k, width - x(plan.reached) - 14 * k), height: bar))
            Text(lang.t("timeline 2 starts here", "a timeline 2 começa aqui")).font(.system(size: max(11 * k, Theme.minimumSize), weight: .semibold)).foregroundStyle(TokenPalette.keyword)
                .framed(CGRect(x: 0, y: next, width: x(plan.reached) + 6 * k, height: bar), alignment: .trailing)
        }
        .frame(maxWidth: 640)
        .frame(height: total)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("One week of backups and archived WAL", "Uma semana de backups e WAL arquivado"))
        .accessibilityValue(lang.t("Starts from the backup of day \(plan.start / Recovery.day + 1)", "Parte do backup do dia \(plan.start / Recovery.day + 1)"))
    }

    private func brick(_ day: Int, y: CGFloat, height: CGFloat) -> some View {
        let gone = plan.missingDay == day
        return Rectangle().fill(gone ? .clear : TokenPalette.type.opacity(0.14))
            .overlay(Rectangle().strokeBorder(gone ? Theme.fail : TokenPalette.type.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: gone ? [3, 3] : [])))
            .framed(CGRect(x: x(day * Recovery.day), y: y, width: x(Recovery.day) - x(0), height: height))
    }

    private func name(_ text: String, y: CGFloat, _ tint: Color) -> some View {
        Text(text).font(.system(size: max(11 * k, Theme.minimumSize), weight: .semibold)).foregroundStyle(tint)
            .framed(CGRect(x: 2, y: y, width: width, height: 15 * k), alignment: .leading)
    }

    // MARK: As notas

    private var note: String {
        if plan.reached < plan.goal { return Self.missing(lang) }
        if plan.bringsAccident { return Self.after(lang) }
        return plan.backupEvery == 7 ? weekly : Self.daily(lang)
    }
    private var weekly: String {
        lang.t("The restore starts from the last backup **before** the target and replays every brick from there. The farther the backup, the longer the replay: here, \(hours(plan.replayHours)) on top of the \(hours(plan.copyHours)) of the copy.",
               "A restauração parte do último backup **antes** do alvo e reaplica cada tijolo dali em diante. Quanto mais longe o backup, mais demora reaplicar: aqui, \(hours(plan.replayHours)) além das \(hours(plan.copyHours)) da cópia.")
    }
    private static func daily(_ lang: AppLanguage) -> String {
        lang.t("With a daily backup there is at most one day of WAL to replay. The RTO falls; the RPO doesn't change, because it depends on how often the WAL leaves the server (`archive_timeout`).",
               "Com backup diário, sobra no máximo um dia de WAL para reaplicar. O RTO cai; o RPO não muda, porque depende de quanto em quanto tempo o WAL sai do servidor (`archive_timeout`).")
    }
    private static func after(_ lang: AppLanguage) -> String {
        lang.t("The WAL records the mistake too. One minute past the accident, the recovery replays the wrong `DELETE` and gives back the same problem, hours later.",
               "O WAL também guarda o erro. Um minuto depois do acidente, a recuperação reaplica o `DELETE` errado e devolve o mesmo problema, horas depois.")
    }
    private static func missing(_ lang: AppLanguage) -> String {
        lang.t("The recovery **stops at the gap**. The WAL that comes after it is intact and useless, because each record builds on the previous ones. Only a backup taken after the gap gets past it.",
               "A recuperação **para no buraco**. O WAL que vem depois está inteiro e não serve, porque cada registro conta com os anteriores. Só um backup feito depois do buraco passa dele.")
    }
}
