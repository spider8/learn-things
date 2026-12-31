import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Chapter 12: a fact's two times, and the validity periods that can't overlap.
enum C12TimeFigures: String, FigureGroup {
    case bitemporalPlane = "bitemporal-plane"
    case priceTimeline = "price-timeline"

    var body: some View {
        switch self {
        case .bitemporalPlane: BitemporalFigure()
        case .priceTimeline: PriceTimelineFigure()
        }
    }
}

extension AppLanguage {
    /// A day of 2025 in the language's short form, counted from January 1.
    func shortDay(_ day: Int) -> String {
        var style = Date.FormatStyle(locale: locale, timeZone: .gmt)
        style = self == .pt ? style.day(.twoDigits).month(.twoDigits) : style.day().month(.abbreviated)
        return CourseDay.date(day).formatted(style)
    }

    func span(_ span: DaySpan) -> String {
        "\(shortDay(Int(span.start))) → \(span.end.map { shortDay(Int($0)) } ?? "∞")"
    }
}

// MARK: Bitemporality

private struct BitemporalFigure: View {
    private enum Moment: Hashable { case before, after, single }
    private enum Question: Hashable { case then, today }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var chosen = Moment.before
    /// The queried point: the day the salary was in effect and the day you're looking from.
    @State private var point = CGPoint(x: 45, y: 50.5)

    /// The last day of the drawing: on the vertical axis, it's today.
    private static let days = 120.0

    private var moment: Moment { photographed.map { [Moment.before, .after, .after, .single][$0 % 4] } ?? chosen }
    private var asked: CGPoint { photographed == 2 ? CGPoint(x: 45, y: Self.days) : point }
    private var rows: [SalaryVersion] { moment == .before ? SalaryVersion.before : moment == .after ? SalaryVersion.after : SalaryVersion.overwritten }
    private var today: Bool { asked.y > Self.days - 2 }

    var body: some View {
        let found = SalaryVersion.answer(rows, on: asked.x, asOf: asked.y)
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Moment", "Momento"), selection: $chosen, options: [
                (.before, lang.t("before the correction", "antes da correção")), (.after, lang.t("after it", "depois dela")), (.single, lang.t("storing only the validity", "guardando só a validade")),
            ])
            FigurePicker(label: lang.t("Question", "Pergunta"), selection: Binding<Question?> {
                asked.x == 45 && asked.y == 50.5 ? .then : asked.x == 45 && today ? .today : nil
            } set: { point = CGPoint(x: 45, y: $0 == .today ? Self.days : 50.5) }, options: [
                (.then, lang.t("Feb 15, seen on Feb 20", "15/02, visto em 20/02")), (.today, lang.t("Feb 15, seen today", "15/02, visto hoje")),
            ])
            SideBySide(minimum: 640, spacing: 22, alignment: .center) {
                plane(found)
                VStack(spacing: 12) {
                    LiveSQL(query, reserving: ["WHERE valid @> date '2025-02-15'\n  AND recorded @>\n      timestamptz '2025-02-20 12:00-03'"])
                    ScoreTile(found.map { lang.number($0.salary) } ?? "—", found == nil ? lang.t("no row: nothing was known yet", "nenhuma linha: nada se sabia ainda") : lang.t("the salary in the answer", "o salário da resposta"),
                              tint: found.map(tint) ?? Theme.secondary, minimum: 200)
                        .fixedSize(horizontal: false, vertical: true)
                    table(found)
                }
                .frame(maxWidth: 330 * scale.figureScale)
            }
            FigureNote(note(moment), reserving: [note(.before), note(.after), note(.single)], lines: .center).frame(maxWidth: 580 * scale.figureScale)
        }
        .animation(.snappy, value: chosen)
    }

    private func tint(_ row: SalaryVersion) -> Color { row.salary == 12_500 ? AccessInk.index : AccessInk.bitmapScan }

    private var query: String {
        let valid = "WHERE valid @> date '\(CourseDay.iso(Int(asked.x)))'"
        if moment == .single { return valid }
        return valid + (today ? "\n  AND upper_inf(recorded)" : "\n  AND recorded @>\n      timestamptz '\(CourseDay.iso(Int(asked.y))) 12:00-03'")
    }

    private func note(_ moment: Moment) -> String {
        switch moment {
        case .before:
            lang.t("One row, one rectangle: since Jan 5 the database has believed that the salary is 12,500 from Jan 1 on. Drag the point: below Jan 5 there is no answer.",
                   "Uma linha, um retângulo: desde 05/01 o banco acredita que o salário é 12.500 de 01/01 em diante. Arraste o ponto: abaixo de 05/01 não há resposta.")
        case .after:
            lang.t("On Mar 10 a raise arrives, backdated to Feb 1. The open rectangle is cut on that day, and two new ones begin. **Nothing was erased**: whoever asks what was known on Feb 20 still finds 12,500.",
                   "Em 10/03 chega um reajuste retroativo a 01/02. O retângulo aberto é cortado nesse dia, e começam dois novos. **Nada foi apagado**: quem pergunta o que se sabia em 20/02 ainda acha 12.500.")
        case .single:
            lang.t("Without the second time, the correction is written over what was there. “What did the payroll say on Feb 20?” answers 13,200, a number nobody knew on that day.",
                   "Sem o segundo tempo, a correção é gravada por cima do que havia. “O que a folha dizia em 20/02?” responde 13.200, um número que ninguém conhecia naquele dia.")
        }
    }

    private func table(_ found: SalaryVersion?) -> some View {
        VStack(spacing: 5) {
            ForEach(rows) { row in
                let lit = row == found
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 3).fill(tint(row).opacity(lit ? 0.6 : 0.25)).overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(tint(row))).frame(width: 13, height: 13)
                    Text(lang.number(row.salary)).fontWeight(.semibold)
                    Spacer(minLength: 4)
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(lang.t("in force ", "vale ") + lang.span(row.valid))
                        if moment != .single { Text(lang.t("known ", "sabido ") + lang.span(row.known)) }
                    }
                    .foregroundStyle(lit ? Theme.text : Theme.secondary)
                }
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4).monospacedDigit())
                .padding(.horizontal, 9).padding(.vertical, 5)
                .background(tint(row).opacity(lit ? 0.16 : 0.04), in: RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Theme.chipRadius, style: .continuous).strokeBorder(lit ? tint(row) : Theme.hairline))
                .transition(.opacity)
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: The plane

    private func plane(_ found: SalaryVersion?) -> some View {
        let s = scale.figureScale, font = Theme.scaled(11, scale: scale, maxFactor: 1.4), months = [0, 31, 59, 90]
        return VStack(alignment: .leading, spacing: 9) {
            Text(moment == .single ? lang.t("when the database knew: not stored", "quando o banco soube: não está guardado") : lang.t("↑ when the database knew", "↑ quando o banco soube"))
                .font(font).foregroundStyle(moment == .single ? AccessInk.wasted : Theme.secondary)
            HStack(alignment: .top, spacing: 6) {
                GeometryReader { proxy in
                    ForEach([Int(Self.days)] + months, id: \.self) { day in
                        Text(day == Int(Self.days) ? lang.t("today", "hoje") : lang.shortDay(day)).font(font.monospacedDigit()).foregroundStyle(Theme.secondary).fixedSize()
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .position(x: proxy.size.width / 2, y: proxy.size.height * (1 - CGFloat(day) / Self.days))
                    }
                }
                .frame(width: 38 * s).opacity(moment == .single ? 0.25 : 1)
                GeometryReader { proxy in canvas(proxy.size, found) }
            }
            .frame(height: 250 * s)
            HStack(spacing: 0) {
                ForEach(months, id: \.self) { Text(lang.shortDay($0)).font(font.monospacedDigit()).foregroundStyle(Theme.secondary).frame(maxWidth: .infinity, alignment: .leading) }
            }
            .padding(.leading, 44 * s)
            Text(lang.t("when the salary was in force →", "quando o salário valia →")).font(font).foregroundStyle(Theme.secondary).frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(maxWidth: 400 * s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Plane of the two times, with \(rows.count) rectangles", "Plano dos dois tempos, com \(rows.count) retângulos"))
        .accessibilityValue("\(CourseDay.iso(Int(asked.x))), \(CourseDay.iso(Int(asked.y)))")
        .accessibilityAdjustableAction { direction in point.y = min(max(asked.y + (direction == .increment ? 10 : -10), 0), Self.days) }
    }

    private func canvas(_ size: CGSize, _ found: SalaryVersion?) -> some View {
        // What has no end goes past the edge, and the clipping takes the open side away.
        func x(_ day: Double) -> CGFloat { size.width * min(max(day, -5), Self.days + 5) / Self.days }
        func y(_ day: Double) -> CGFloat { size.height * (1 - min(max(day, -5), Self.days + 5) / Self.days) }
        let at = CGPoint(x: x(asked.x), y: y(asked.y))
        return ZStack(alignment: .topLeading) {
            Rectangle().fill(Theme.fill.opacity(0.5))
            ForEach(rows) { row in
                let lit = row == found, left = x(row.valid.start), right = x(row.valid.end ?? 1000), top = y(row.known.end ?? 1000), bottom = y(row.known.start)
                Rectangle().fill(tint(row).opacity(lit ? 0.42 : 0.16)).overlay(Rectangle().strokeBorder(tint(row).opacity(lit ? 1 : 0.6), lineWidth: lit ? 2 : 1))
                    .overlay {
                        Text(lang.number(row.salary)).font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .bold).monospacedDigit()).foregroundStyle(tint(row)).fixedSize()
                            .offset(x: row.valid.end == nil ? size.width * 0.08 : 0, y: row.valid.end == nil ? -size.height * 0.09 : 0)
                    }
                    .frame(width: right - left, height: bottom - top).offset(x: left, y: top)
                    .transition(.opacity)
            }
            Path { $0.move(to: CGPoint(x: 0, y: at.y)); $0.addLine(to: at); $0.addLine(to: CGPoint(x: at.x, y: size.height)) }
                .stroke(AccessInk.now, style: StrokeStyle(lineWidth: 1.25, dash: [4, 3]))
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Theme.hairline))
        .overlay {
            Circle().fill(AccessInk.now).overlay(Circle().strokeBorder(Theme.text.opacity(0.7), lineWidth: 1.5)).frame(width: 13, height: 13).position(at)
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { drag in
            point = CGPoint(x: min(max((drag.location.x / size.width * Self.days).rounded(.down), 0), Self.days - 1), y: min(max((1 - drag.location.y / size.height) * Self.days, 0), Self.days).rounded(.down) + 0.5)
            if point.y > Self.days - 2 { point.y = Self.days }
        })
    }
}

// MARK: Validity periods

private struct PriceTimelineFigure: View {
    private enum Request: Hashable, CaseIterable { case day, price, shelf }

    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.figureStep) private var photographed
    @State private var chosen = Request.day
    @State private var product = 0
    /// Where the request starts, in days since January 1.
    @State private var starts: [Request: Double] = [.day: 134, .price: 120, .shelf: 59]

    private static let axis = -31.0...365.0

    private var request: Request { photographed.map { [Request.day, .price, .shelf, .shelf][$0 % 4] } ?? chosen }
    private var start: Double { photographed == 3 ? -31 : starts[request]!.rounded() }
    private var asked: DaySpan { DaySpan(start, start + (request == .day ? 1 : request == .price ? 31 : 184)) }

    var body: some View {
        let history = PriceHistory.all[product], price = history.price(on: start)
        let conflicts = history.conflicts(asked), hole = history.uncovered(asked)
        let good = request == .day ? price != nil : request == .price ? conflicts.isEmpty : hole == nil
        VStack(spacing: 14) {
            PickerRow {
                FigurePicker(label: lang.t("Request", "Pedido"), selection: $chosen, options: Request.allCases.map { ($0, name($0)) })
                NamedPicker(label: lang.t("Product", "Produto"), selection: $product, options: PriceHistory.all.indices.map { ($0, "\(PriceHistory.all[$0].product)") })
            }
            LiveSQL(command(history), reserving: ["INSERT INTO price_hist VALUES (1, 8499.00,\n  '[2025-05-01 00:00-03, 2025-06-01 00:00-03)')"])
            strips(history, price, good: good, bad: request == .price ? conflicts : request == .shelf ? [hole].compactMap { $0 } : [])
            ValueSlider(label: request == .day ? lang.t("day", "dia") : lang.t("starts on", "começa em"), value: Binding { start } set: { starts[request] = $0 }, range: Self.axis.lowerBound...(request == .shelf ? 180 : 330), text: lang.shortDay(Int(start)))
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Image(systemName: good ? "checkmark.circle.fill" : "xmark.circle.fill").foregroundStyle(good ? AccessInk.kept : AccessInk.wasted).accessibilityHidden(true)
                FigureNote(verdict(price, conflicts, hole), color: Theme.text)
            }
            FigureNote(note(request, history), reserving: Request.allCases.map { note($0, history) }, lines: .center).frame(maxWidth: 580 * scale.figureScale)
        }
        .frame(maxWidth: 660 * scale.figureScale)
        .animation(.snappy, value: chosen)
        .animation(.snappy, value: product)
    }

    private func name(_ request: Request) -> String {
        switch request {
        case .day: lang.t("the price on a day", "o preço num dia")
        case .price: lang.t("a new price", "um preço novo")
        case .shelf: lang.t("a showcase", "uma vitrine")
        }
    }

    private func money(_ cents: Int) -> String { lang.fraction(Double(cents) / 100, digits: 2) }

    private func command(_ history: PriceHistory) -> String {
        let range = "'[\(CourseDay.iso(Int(asked.start))) 00:00-03, \(CourseDay.iso(Int(asked.end!))) 00:00-03)'"
        return switch request {
        case .day: "SELECT price FROM price_hist WHERE product_id = \(history.product)\n  AND valid_period @> timestamptz '\(CourseDay.iso(Int(start))) 12:00-03'"
        case .price: "INSERT INTO price_hist VALUES (\(history.product), \(history.product == 1 ? "8499.00" : "99.90"),\n  \(range))"
        case .shelf: "INSERT INTO showcase VALUES (\(history.product),\n  \(range))"
        }
    }

    private func verdict(_ price: PriceHistory.Price?, _ conflicts: [DaySpan], _ hole: DaySpan?) -> String {
        switch request {
        case .day:
            price.map { "**\(money($0.cents))**, " + lang.t("from the row in force ", "da linha que vale ") + lang.span($0.span) } ?? lang.t("no row: this day has no price", "nenhuma linha: este dia não tem preço")
        case .price:
            // The validity periods are neighbors: what each one has of the request joins up with
            // what the next one has.
            conflicts.first.map { "`23P01`: " + lang.t("two prices would be in force ", "dois preços valeriam ") + lang.span(DaySpan($0.start, conflicts.last!.end)) } ?? lang.t("it goes in: no price is in force in this period", "entra: nenhum preço vale neste período")
        case .shelf:
            hole.map { "`23503`: " + lang.t("no price from \(lang.shortDay(Int($0.start))) to \(lang.shortDay(Int($0.end!)))", "sem preço de \(lang.shortDay(Int($0.start))) a \(lang.shortDay(Int($0.end!)))") } ?? lang.t("it goes in: the prices cover the whole period", "entra: as vigências cobrem o período inteiro")
        }
    }

    private func note(_ request: Request, _ history: PriceHistory) -> String {
        switch request {
        case .day:
            let change = lang.shortDay(Int(history.prices[1].span.start))
            return lang.t("The periods don't overlap, and so a day has at most one price. The end belongs to the next one: on \(change) the new price is already in force.",
                          "As vigências não se sobrepõem, e por isso um dia tem no máximo um preço. O fim pertence à seguinte: em \(change) já vale o preço novo.")
        case .price:
            return lang.t("`WITHOUT OVERLAPS` compares the new row with the ones of the same product. The last period has no end: for a promotion to fit, the row in force has to be closed first.",
                          "`WITHOUT OVERLAPS` compara a linha nova com as do mesmo produto. A última vigência não tem fim: para uma promoção caber, é preciso antes fechar a linha que está valendo.")
        case .shelf:
            return lang.t("The foreign key with `PERIOD` doesn't ask for one row that covers everything: several contiguous ones will do, as long as the **union** leaves no hole.",
                          "A FK com `PERIOD` não pede uma linha que cubra tudo: valem várias, vizinhas, desde que a **união** não deixe buraco.")
        }
    }

    /// The timeline: the stored validity periods on top, the request below, and in red where they
    /// don't agree.
    private func strips(_ history: PriceHistory, _ price: PriceHistory.Price?, good: Bool, bad: [DaySpan]) -> some View {
        let s = scale.figureScale, font = Theme.scaled(11, scale: scale, maxFactor: 1.4), bar = 24 * s, title = 18 * s
        return GeometryReader { proxy in
            let unit = proxy.size.width / (Self.axis.upperBound - Self.axis.lowerBound)
            let x = { (day: Double?) in CGFloat(min(day ?? 400, 400) - Self.axis.lowerBound) * unit }
            let tint = good ? AccessInk.kept : AccessInk.wasted
            ZStack(alignment: .topLeading) {
                ForEach(0..<13) { month in
                    let day = Double([-31, 0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334][month])
                    Rectangle().fill(Theme.hairline).frame(width: 1, height: 2 * (bar + title) + 6).offset(x: x(day))
                    if month % 3 == 1 { Text(lang.shortDay(Int(day))).font(font.monospacedDigit()).foregroundStyle(Theme.secondary).fixedSize().offset(x: x(day) + 3, y: 2 * (bar + title) + 6) }
                }
                ForEach(history.prices.indices, id: \.self) { i in
                    let row = history.prices[i], used = request == .day ? row == price : request == .shelf && row.span.overlap(asked) != nil
                    let left = x(row.span.start), width = x(row.span.end) - left
                    Text(money(row.cents)).font(font.weight(used ? .bold : .medium).monospacedDigit()).foregroundStyle(used ? Theme.text : Theme.secondary).fixedSize()
                        .position(x: left + (min(x(row.span.end), proxy.size.width) - left) / 2, y: title / 2)
                    Rectangle().fill(AccessInk.index.opacity(used ? 0.5 : 0.2)).overlay(Rectangle().strokeBorder(AccessInk.index.opacity(used ? 1 : 0.6), lineWidth: used ? 1.75 : 1))
                        .frame(width: width, height: bar).offset(x: left, y: title)
                }
                if request == .day {
                    Rectangle().fill(AccessInk.now).frame(width: 2, height: 2 * bar + title).offset(x: x(start) - 1, y: title - 4)
                } else {
                    let left = x(asked.start), right = x(asked.end), y = 2 * title + bar + 6
                    Rectangle().fill(tint.opacity(0.28)).overlay(Rectangle().strokeBorder(tint, lineWidth: 1.75)).frame(width: right - left, height: bar).offset(x: left, y: y)
                    ForEach(bad, id: \.self) { span in
                        Rectangle().fill(AccessInk.wasted.opacity(0.4)).frame(width: x(span.end ?? asked.end) - x(span.start), height: 2 * bar + title + 6).offset(x: x(span.start), y: title)
                    }
                    Text(name(request)).font(font).foregroundStyle(Theme.text).fixedSize().offset(x: min(left, proxy.size.width - 90 * s), y: y - title + 1)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            .clipped()
        }
        .frame(height: 2 * (bar + title) + 6 + 16 * s)
        .contentShape(Rectangle())
        .accessibilityHidden(true)
    }
}
