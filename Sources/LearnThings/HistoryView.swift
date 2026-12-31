import LearnCore
import LearnUI
import SwiftUI

/// History: the streak, the calendar of the last months and what was studied on each day.
struct HistoryPage: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale

    var body: some View {
        let lang = library.language
        let history = library.history
        let days = HistoryTimeline.days(history.days, catalogs: library.catalogs, places: library.placeLists, order: Courses.ids)
        ScrollViewReader { proxy in
            ScrollView {
                // Lazy and a direct child of the scroll view: a day from months ago, not yet built,
                // must be reachable by the calendar's `scrollTo`.
                LazyVStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(lang.t("History", "Histórico"))
                            .font(Theme.pageTitle(scale))
                            .foregroundStyle(Theme.text)
                        Text(lang.t(
                            "Every day you studied: exercises solved, questions answered, chapters read to the end and reviews. Opening a hint or the solution doesn't count.",
                            "Cada dia em que você estudou: exercícios resolvidos, perguntas respondidas, capítulos lidos até o fim e revisões. Abrir uma dica ou a solução não conta."))
                            .font(Theme.scaled(15, scale: scale, maxFactor: 1.4))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if days.isEmpty {
                        ContentUnavailableView(
                            lang.t("Nothing studied yet", "Nada estudado ainda"),
                            systemImage: "calendar",
                            description: Text(lang.t(
                                "Solve an exercise, answer a question or read a chapter to the end, and the day shows up here.",
                                "Resolva um exercício, responda uma pergunta ou leia um capítulo até o fim, e o dia aparece aqui."))
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                    } else {
                        StreakStats(history: history)
                        StudyCalendar(history: history) { day in
                            withAnimation(.easeOut(duration: 0.25)) { proxy.scrollTo(day, anchor: .top) }
                        }
                        ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                            let quiet = index == 0 ? 0 : day.day.days(until: days[index - 1].day) - 1
                            VStack(alignment: .leading, spacing: 24) {
                                if quiet > 0 { QuietDays(count: quiet) }
                                HistoryDaySection(day: day, today: history.today)
                            }
                            .id(day.day)
                        }
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 28)
                .padding(.bottom, 32)
                .frame(maxWidth: Theme.overviewGridMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// The current streak, the longest one and the days studied.
private struct StreakStats: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    let history: StudyHistory

    var body: some View {
        let lang = library.language
        let current = history.currentStreak
        let studied = history.studiedDays.count
        let shape = RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
        HStack(spacing: 0) {
            stat(current, lang.t(current == 1 ? "day in a row" : "days in a row", current == 1 ? "dia seguido" : "dias seguidos"),
                 symbol: "flame.fill", tint: current > 0 ? Theme.warn : Theme.tertiary)
            Divider().padding(.vertical, 12)
            stat(history.longestStreak, lang.t("longest streak", "maior sequência"), symbol: "trophy", tint: Theme.secondary)
            Divider().padding(.vertical, 12)
            stat(studied, lang.t(studied == 1 ? "day studied" : "days studied", studied == 1 ? "dia estudado" : "dias estudados"), symbol: "calendar", tint: Theme.secondary)
        }
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(Theme.hairline))
    }

    private func stat(_ value: Int, _ label: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            // In a narrow window the icon gives way to the full name.
            if pane.pageWidth >= 560 * min(scale, 1.4) {
                Image(systemName: symbol)
                    .font(.system(size: 18 * min(scale, 1.4), weight: .medium))
                    .foregroundStyle(tint)
                    .frame(width: 24)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text("\(value)")
                    .font(Theme.scaled(22, scale: scale, maxFactor: 1.4, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.text)
                Text(label)
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// The last weeks, as many as fit (from 3 months to a year), one square per day, stronger the more
/// was studied. With the whole year showing, the squares grow with the width. Clicking a day with
/// study scrolls the list to it.
private struct StudyCalendar: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    let history: StudyHistory
    let select: (StudyDay) -> Void
    private static let padding: CGFloat = 16

    var body: some View {
        let lang = library.language
        let today = history.today
        // From the screen, and not measured here: the squares have a fixed size and, when the
        // window shrinks, would hold on to the old measurement.
        let width = pane.pageWidth - 2 * Self.padding
        let labels = 22 * min(scale, 1.4)
        // A square and the gap to the next, which is 3/16 of it.
        let smallest = 16 * min(scale, 1.4)
        let count = min(max(Int((width - labels) / smallest), 13), 53)
        let step = max(smallest, min((width - labels) / CGFloat(count), 26))
        let gap = step * 3 / 16
        let cell = step - gap
        let labelSize = max(Theme.minimumSize, min(cell * 10 / 13, 12 * min(scale, 1.4)))
        let weeks = HistoryTimeline.weeks(endingWith: today, count: count)
        let shape = RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: gap) {
                VStack(alignment: .trailing, spacing: gap) {
                    Color.clear.frame(width: 0, height: cell)
                    ForEach(0..<7, id: \.self) { row in
                        Text(row % 2 == 0 ? weekdayName(row) : "")
                            .font(.system(size: labelSize))
                            .foregroundStyle(Theme.secondary)
                            .frame(height: cell)
                    }
                }
                .frame(width: labels, alignment: .trailing)
                ForEach(Array(weeks.enumerated()), id: \.offset) { index, week in
                    VStack(spacing: gap) {
                        Text(monthLabel(week, isFirst: index == 0))
                            .font(.system(size: labelSize))
                            .foregroundStyle(Theme.secondary)
                            .fixedSize()
                            .frame(width: cell, height: cell, alignment: .leading)
                        ForEach(week, id: \.self) { day in
                            square(day, today: today, size: cell)
                        }
                    }
                }
            }
            HStack(spacing: gap) {
                Spacer(minLength: 0)
                Text(lang.t("Less", "Menos"))
                    .padding(.trailing, 4)
                ForEach(0..<5, id: \.self) { level in
                    RoundedRectangle(cornerRadius: cell * 0.2, style: .continuous)
                        .fill(color(level))
                        .frame(width: cell, height: cell)
                }
                Text(lang.t("More", "Mais"))
                    .padding(.leading, 4)
            }
            .font(.system(size: labelSize + 0.5))
            .foregroundStyle(Theme.secondary)
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Self.padding)
        .background(Theme.fill, in: shape)
        .overlay(shape.strokeBorder(Theme.hairline))
    }

    @ViewBuilder private func square(_ day: StudyDay, today: StudyDay, size: CGFloat) -> some View {
        let record = history.days[day]
        let count = record?.activityCount ?? 0
        let shape = RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
        if day > today {
            Color.clear.frame(width: size, height: size)
        } else {
            Button { select(day) } label: {
                shape.fill(color(Self.level(count)))
                    .overlay(day == today ? shape.strokeBorder(Theme.secondary, lineWidth: 1) : nil)
                    .frame(width: size, height: size)
            }
            .buttonStyle(.plain)
            .disabled(count == 0)
            .help(label(day, record))
            .accessibilityLabel(label(day, record))
        }
    }

    static func level(_ count: Int) -> Int {
        switch count {
        case 0: 0
        case 1...2: 1
        case 3...5: 2
        case 6...9: 3
        default: 4
        }
    }

    private func color(_ level: Int) -> Color {
        level == 0 ? Theme.selection : Theme.pass.opacity([0, 0.35, 0.55, 0.78, 1][level])
    }

    private func label(_ day: StudyDay, _ record: StudyDayRecord?) -> String {
        let date = day.date().formatted(.dateTime.day().month(.wide).locale(library.language.locale))
        let summary = record?.summary(library.language) ?? ""
        return summary.isEmpty ? date + ": " + library.t("nothing studied", "nada estudado") : date + ": " + summary
    }

    private func weekdayName(_ row: Int) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = library.language.locale
        // `shortWeekdaySymbols` starts on Sunday; row 0 is Monday.
        return calendar.veryShortWeekdaySymbols[(row + 1) % 7]
    }

    /// The month name in the week of day 1. The first column gets its month if there is still room
    /// before the next one, so the names don't touch.
    private func monthLabel(_ week: [StudyDay], isFirst: Bool) -> String {
        let start = week.first { $0.day == 1 } ?? (isFirst && week[0].day <= 14 ? week[0] : nil)
        return start?.date().formatted(.dateTime.month(.abbreviated).locale(library.language.locale)) ?? ""
    }
}

/// "3 days without studying", between two days of the list.
private struct QuietDays: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    let count: Int

    var body: some View {
        HStack(spacing: 10) {
            Rectangle().fill(Theme.hairline).frame(width: 18, height: 1)
            Text(library.t(count == 1 ? "1 day without study" : "\(count) days without study",
                           count == 1 ? "1 dia sem estudo" : "\(count) dias sem estudo"))
                .font(Theme.scaled(12, scale: scale, maxFactor: 1.4))
                .foregroundStyle(Theme.tertiary)
            Rectangle().fill(Theme.hairline).frame(height: 1)
        }
    }
}

/// A day of the list: the date, the summary, what was done in each course and the reviews.
private struct HistoryDaySection: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    @Environment(\.pane) private var pane
    let day: HistoryDay
    let today: StudyDay

    var body: some View {
        let lang = library.language
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(Theme.scaled(15, scale: scale, maxFactor: 1.4, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text(library.history.days[day.day]?.summary(lang) ?? "")
                    .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
            if !day.entries.isEmpty {
                StudyItemList(rows: day.entries.map(row), columns: pane.listColumns(scale))
            }
            if day.reviewed > 0 {
                HStack(spacing: 8) {
                    Image(systemName: "clock.arrow.trianglehead.counterclockwise.rotate.90")
                        .foregroundStyle(Theme.secondary)
                        .accessibilityHidden(true)
                    Text(lang.t(day.reviewed == 1 ? "Reviewed 1 item, \(day.reviewedRight) right" : "Reviewed \(day.reviewed) items, \(day.reviewedRight) right",
                                day.reviewed == 1 ? "Revisou 1 item, \(day.reviewedRight) certo" : "Revisou \(day.reviewed) itens, \(day.reviewedRight) certos"))
                        .foregroundStyle(Theme.secondary)
                    if day.day == today, !library.reviewQueue.isEmpty {
                        Button(lang.t("Continue Review", "Continuar revisão")) { library.show(.review) }
                            .buttonStyle(.link)
                    }
                }
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                .padding(.leading, 4)
            }
        }
    }

    private var title: String {
        let lang = library.language
        if day.day == today { return lang.t("Today", "Hoje") }
        if day.day == today.adding(days: -1) { return lang.t("Yesterday", "Ontem") }
        let year = day.day.year == today.year ? "" : " \(day.day.year)"
        return day.day.date().formatted(.dateTime.weekday(.wide).day().month(.wide).locale(lang.locale)) + year
    }

    private func row(_ entry: HistoryEntry) -> StudyItemRow {
        let lang = library.language
        let note = switch entry.kind {
        case .read: lang.t("read", "leu")
        case .solved: lang.t("solved", "resolveu")
        case .right: lang.t("right", "acertou")
        case .missed: lang.t("wrong", "errou")
        }
        let target: StudyItemRow.Target = entry.title == nil ? .none : entry.kind == .read ? .route(entry.target) : .item(entry.target)
        return StudyItemRow(id: entry.id, course: entry.course, title: entry.title ?? entry.target, place: entry.place,
                            note: note, warns: entry.kind == .missed, showsCourse: true, target: target)
    }
}

/// The streak in All courses, on a row that opens History.
struct StreakLine: View {
    @Environment(Library.self) private var library
    @Environment(\.textScale) private var scale
    @State private var hovered = false

    var body: some View {
        let lang = library.language
        let history = library.history
        let streak = history.currentStreak
        let done = history.days[history.today]?.summary(lang) ?? ""
        Button { library.show(.history) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(Theme.warn)
                    .accessibilityHidden(true)
                Text(lang.t(streak == 1 ? "1 day in a row" : "\(streak) days in a row", streak == 1 ? "1 dia seguido" : "\(streak) dias seguidos"))
                    .fontWeight(.semibold)
                    .foregroundStyle(Theme.text)
                Text("·").foregroundStyle(Theme.tertiary)
                Text(done.isEmpty
                     ? lang.t("study today to keep it", "estude hoje para manter")
                     : lang.t("today: ", "hoje: ") + done)
                    .foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.tertiary)
                    .opacity(hovered ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .font(Theme.scaled(13.5, scale: scale, maxFactor: 1.4))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(lang.t("History (⌃⌘H)", "Histórico (⌃⌘H)"))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
