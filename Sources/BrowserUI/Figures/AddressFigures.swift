import LearnCore
import LearnUI
import SwiftUI

/// Os endereços: de onde vem cada parte de um endereço relativo, e a lista do histórico.
enum AddressFigures: String, FigureGroup {
    case urlResolve = "url-resolve"
    case historyStack = "history-stack"

    var body: some View {
        switch self {
        case .urlResolve: URLResolveFigure()
        case .historyStack: HistoryFigure()
        }
    }
}

/// Um endereço lido como `parseURL` lê, guardando de onde cada parte veio. O teste compara com a peça.
struct AddressSketch: Equatable {
    enum Source { case page, link }
    struct Segment: Equatable { let text: String; let source: Source }

    var scheme: String, schemeSource = Source.link
    var host: String, hostSource = Source.link
    var port: Int?
    var path: [Segment]
    var query: String?, querySource = Source.link
    var fragment: String?

    var text: String {
        "\(scheme)://\(host)\(port.map { ":\($0)" } ?? "")/\(path.map(\.text).joined(separator: "/"))" + (query.map { "?\($0)" } ?? "") + (fragment.map { "#\($0)" } ?? "")
    }

    private static let ports = ["http": 80, "https": 443]

    /// O endereço absoluto ou, com uma página, o relativo a ela.
    static func parse(_ input: String, page: AddressSketch? = nil) -> AddressSketch? {
        var rest = String(String.UnicodeScalarView(input.unicodeScalars.drop { $0.value <= 0x20 }.reversed().drop { $0.value <= 0x20 }.reversed()))
        rest.unicodeScalars.removeAll { "\t\n\r".unicodeScalars.contains($0) }
        let fragment = cut(&rest, "#").map { encode($0, "\"<>`") }
        var name = ""
        let named = rest.firstMatch(of: /^([A-Za-z][A-Za-z0-9+.\-]*):/)
        if let named {
            name = named.1.lowercased()
            guard ports[name] != nil else { return nil }
            rest.removeSubrange(named.range)
        }
        let slashes = rest.prefix { $0 == "/" || $0 == "\\" }.count
        if named != nil, page?.scheme != name || slashes >= 2 {
            return absolute(name, String(rest.dropFirst(slashes)), fragment)
        }
        guard let page else { return nil }
        if slashes >= 2 {
            var other = absolute(page.scheme, String(rest.dropFirst(slashes)), fragment)
            other?.schemeSource = .page
            return other
        }
        let query = cut(&rest, "?").map { encode($0, "\"#<>'") }
        var out = page
        out.schemeSource = .page
        out.hostSource = .page
        out.fragment = fragment
        let lent = page.path.map { Segment(text: $0.text, source: .page) }
        if rest.isEmpty {
            out.path = lent
            if let query { (out.query, out.querySource) = (query, .link) } else { out.querySource = .page }
            return out
        }
        (out.query, out.querySource) = (query, .link)
        out.path = resolve(slashes > 0 ? [] : Array(lent.dropLast()), rest)
        return out
    }

    private static func absolute(_ scheme: String, _ text: String, _ fragment: String?) -> AddressSketch? {
        let authority = text.prefix { !"/\\?".contains($0) }
        guard let match = authority.wholeMatch(of: /([^:]+)(?::(\d*))?/), !match.1.contains(where: { $0.isWhitespace || "<>[]^|%@".contains($0) }) else { return nil }
        let digits = match.2 ?? "", port = Int(digits)
        guard digits.isEmpty || (port ?? .max) <= 65535 else { return nil }
        var rest = String(text.dropFirst(authority.count))
        let query = cut(&rest, "?").map { encode($0, "\"#<>'") }
        return AddressSketch(scheme: scheme, host: match.1.lowercased(), port: port == ports[scheme] ? nil : port, path: resolve([], rest), query: query, fragment: fragment)
    }

    /// Tira de `text` o que vem depois do primeiro `mark`, com ele.
    private static func cut(_ text: inout String, _ mark: Character) -> String? {
        guard let at = text.firstIndex(of: mark) else { return nil }
        defer { text = String(text[..<at]) }
        return String(text[text.index(after: at)...])
    }

    private static func resolve(_ start: [Segment], _ path: String) -> [Segment] {
        var out = start
        let trimmed = path.first == "/" || path.first == "\\" ? path.dropFirst() : path[...]
        let segments = trimmed.split(omittingEmptySubsequences: false) { $0 == "/" || $0 == "\\" }
        for (index, raw) in segments.enumerated() {
            let last = index == segments.count - 1
            switch raw.lowercased().replacingOccurrences(of: "%2e", with: ".") {
            case "..":
                _ = out.popLast()
                if last { out.append(Segment(text: "", source: .link)) }
            case ".": if last { out.append(Segment(text: "", source: .link)) }
            default: out.append(Segment(text: encode(String(raw), "\"#<>?^`{}"), source: .link))
            }
        }
        return out
    }

    /// Um `usuário:senha@` antes do host, que o `parseURL` do curso recusa.
    static func hasCredentials(_ text: String) -> Bool {
        text.firstMatch(of: /^(?:[A-Za-z][A-Za-z0-9+.\-]*:)?\/\/[^\/?#]*@/) != nil
    }

    private static func encode(_ text: String, _ extra: String) -> String {
        text.unicodeScalars.map { c in
            (0x21...0x7E).contains(c.value) && !extra.unicodeScalars.contains(c) ? String(c) : String(c).utf8.map { String(format: "%%%02X", $0) }.joined()
        }.joined()
    }
}

extension AddressSketch {
    static func page(_ lang: AppLanguage) -> String { lang.t("http://pocket.test/history/css.html?v=2#end", "http://pocket.test/historia/css.html?v=2#fim") }

    static func links(_ lang: AppLanguage) -> [String] {
        ["mosaic.html", "../index.html", "../../../index.html", "/index.html", "?v=3", lang.t("#top", "#topo"), lang.t("//other.test/x", "//outro.test/x"), lang.t("%2e%2e/café.html", "%2e%2e/página.html")]
    }
}

private struct URLResolveFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    /// O que o aluno digitou; sem nada, o exemplo do idioma.
    @State private var typedPage: String?
    @State private var typedLink: String?
    @State private var example = 1

    private static let page = EngineInk.html
    private static let link = EngineInk.click

    private var cases: [String] { AddressSketch.links(lang) }
    private var page: String { typedPage ?? AddressSketch.page(lang) }
    private var link: String { typedLink ?? cases[example] }

    private func open(_ text: String) {
        let known = cases.firstIndex(of: text)
        example = known ?? example
        typedLink = known == nil ? text : nil
    }

    var body: some View {
        let base = AddressSketch.parse(page), result = base.flatMap { AddressSketch.parse(link, page: $0) }
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                field(lang.t("the page", "a página"), Binding { page } set: { typedPage = $0 == AddressSketch.page(lang) ? nil : $0 }, Self.page)
                if let base { lent(base, result) }
                field(lang.t("the link", "o link"), Binding { link } set: { open($0) }, Self.link)
                FlowLayout(spacing: 6) {
                    ForEach(cases, id: \.self) { example in
                        Button { open(example) } label: { Text(verbatim: example).fontDesign(.monospaced) }
                            .tint(example == link ? Self.link : nil)
                    }
                }
                .figureControls()
            }
            VStack(spacing: 8) {
                FigureTitle(lang.t("where it goes", "aonde ele leva")).fixedSize()
                if let result {
                    FlowLayout(spacing: 3) { ForEach(parts(result)) { chip($0) } }
                } else {
                    PageLabel([page, link].contains(where: AddressSketch.hasCredentials)
                              ? lang.t("the course does not read a user and password", "o curso não lê usuário e senha")
                              : lang.t("not an http or https address", "não é um endereço http ou https"), color: Theme.fail, size: 13)
                }
            }
            .frame(minHeight: 72 * scale.figureScale, alignment: .top)
            HStack(spacing: 16) {
                key(Self.page, lang.t("lent by the page", "emprestado da página"))
                key(Self.link, lang.t("from the link", "do link"))
            }
        }
        .frame(maxWidth: 640)
        .animation(still ? nil : .smooth(duration: 0.3), value: link)
    }

    private struct Part: Identifiable {
        let id: String
        let text: String
        let name: String
        let color: Color
        var used = true
    }

    private func field(_ name: String, _ text: Binding<String>, _ color: Color) -> some View {
        HStack(spacing: 10) {
            PageLabel(name, color: color, size: 12.5, strong: true).frame(minWidth: 62 * scale.figureScale, alignment: .trailing)
            FigureField(name: name, text: text)
        }
    }

    private func color(_ source: AddressSketch.Source) -> Color { source == .page ? Self.page : Self.link }

    private func parts(_ url: AddressSketch) -> [Part] {
        var out = [Part(id: "scheme", text: url.scheme + "://", name: lang.t("scheme", "esquema"), color: color(url.schemeSource)),
                   Part(id: "host", text: url.host + (url.port.map { ":\($0)" } ?? ""), name: "host", color: color(url.hostSource))]
        for (index, segment) in url.path.enumerated() {
            out.append(Part(id: "path\(index)", text: "/" + segment.text, name: index == 0 ? lang.t("path", "caminho") : "", color: color(segment.source)))
        }
        if let query = url.query { out.append(Part(id: "query", text: "?" + query, name: "query", color: color(url.querySource))) }
        if let fragment = url.fragment { out.append(Part(id: "fragment", text: "#" + fragment, name: lang.t("fragment", "fragmento"), color: Self.link)) }
        return out
    }

    /// O endereço da página, com o que o link não aproveita riscado.
    private func lent(_ base: AddressSketch, _ result: AddressSketch?) -> some View {
        let kept = result?.path.count { $0.source == .page } ?? 0
        let parts = parts(base).map { part in
            let used = switch part.id {
            case "scheme": result?.schemeSource == .page
            case "host": result?.hostSource == .page
            case "query": result?.query != nil && result?.querySource == .page
            case "fragment": false
            default: Int(part.id.dropFirst(4))! < kept
            }
            return Part(id: part.id, text: part.text, name: "", color: Self.page, used: used)
        }
        return FlowLayout(spacing: 3) { ForEach(parts) { chip($0) } }.padding(.leading, 72 * scale.figureScale)
    }

    private func chip(_ part: Part) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return VStack(spacing: 2) {
            Text(verbatim: part.text)
                .strikethrough(!part.used, color: Theme.tertiary)
                .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .medium, design: .monospaced))
                .foregroundStyle(part.used ? Theme.text : Theme.tertiary)
                .lineLimit(1)
                .padding(.horizontal, 6).padding(.vertical, 3)
                .background(part.color.opacity(part.used ? 0.2 : 0), in: shape)
                .overlay(shape.strokeBorder(part.used ? part.color : Theme.hairline))
            if !part.name.isEmpty { PageLabel(part.name, color: Theme.secondary, size: 10.5) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(part.used ? "" : lang.t("left behind", "deixado para trás"))
    }

    private func key(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 3).fill(color.opacity(0.2)).overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(color)).frame(width: 13, height: 13)
            PageLabel(text, size: 11.5)
        }
    }
}

private struct FigureField: View {
    @Environment(\.textScale) private var scale
    let name: String
    @Binding var text: String

    var body: some View {
        TextField(name, text: $text)
            .accessibilityLabel(name)
            .textFieldStyle(.plain)
            .labelsHidden()
            .autocorrectionDisabled()
            .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, design: .monospaced))
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(Theme.text.opacity(0.06), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Theme.hairline))
            .frame(maxWidth: 460 * scale.figureScale)
    }
}

// MARK: - Histórico

/// A lista e o lugar nela, com as regras da `History` da peça.
struct HistorySketch: Equatable {
    /// Cada visita tem um número, para a mesma página poder aparecer duas vezes.
    struct Visit: Identifiable, Equatable { let id: Int; let page: String }

    private(set) var entries: [Visit] = []
    private(set) var index = -1
    private var made = 0

    init(_ pages: [String] = []) { pages.forEach { visit($0) } }

    var canGoBack: Bool { index > 0 }
    var canGoForward: Bool { index < entries.count - 1 }

    mutating func visit(_ page: String) {
        entries.removeSubrange((index + 1)...)
        entries.append(Visit(id: made, page: page))
        made += 1
        index = entries.count - 1
    }

    mutating func back() { if canGoBack { index -= 1 } }
    mutating func forward() { if canGoForward { index += 1 } }
}

private struct HistoryFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var history = Self.start
    @State private var event = Event.start

    private enum Event: CaseIterable { case start, back, forward, visit, cut, full }
    /// Quantos cartões cabem nas fileiras reservadas.
    private static let limit = 7

    private static let pages = ["index", "worldwideweb", "mosaic", "css", "blink"]

    /// Duas visitas à frente, para a primeira visita nova já derrubar alguma coisa.
    private static var start: HistorySketch {
        var history = HistorySketch(["index", "worldwideweb", "mosaic", "css"])
        history.back()
        history.back()
        return history
    }

    var body: some View {
        VStack(spacing: 16) {
            FlowLayout(spacing: 8) {
                Button { act(.back) { $0.back() } } label: { Label(lang.t("Back", "Voltar"), systemImage: "chevron.left") }.disabled(!history.canGoBack)
                Button { act(.forward) { $0.forward() } } label: { Label(lang.t("Forward", "Avançar"), systemImage: "chevron.right") }.disabled(!history.canGoForward)
                Menu(lang.t("Visit", "Visitar")) {
                    ForEach(Self.pages, id: \.self) { page in
                        Button(page + ".html") { act(history.canGoForward ? .cut : .visit) { $0.visit(page) } }
                    }
                }
                .fixedSize()
                .disabled(isFull)
                Button { act(.start) { $0 = Self.start } } label: { Label(lang.t("Start over", "Recomeçar"), systemImage: "arrow.counterclockwise") }
            }
            .figureControls()
            FlowLayout(spacing: 8) {
                ForEach(Array(history.entries.enumerated()), id: \.element.id) { index, visit in
                    card(visit.page, index)
                        .transition(.asymmetric(insertion: .scale(scale: 0.8).combined(with: .opacity), removal: .offset(y: 46).combined(with: .opacity)))
                }
            }
            // Duas fileiras de cartões reservadas na largura do inspetor.
            .frame(minHeight: 112 * scale.figureScale)
            FigureNote(note(event), reserving: Event.allCases.map(note), lines: .center).frame(maxWidth: 560)
        }
    }

    private func act(_ event: Event, _ change: (inout HistorySketch) -> Void) {
        withAnimation(still ? nil : .smooth(duration: 0.45)) { change(&history) }
        self.event = isFull ? .full : event
    }

    /// Mais uma visita não caberia. Com páginas à frente cabe: ela as corta.
    private var isFull: Bool { history.entries.count == Self.limit && !history.canGoForward }

    private func card(_ page: String, _ index: Int) -> some View {
        let here = index == history.index, ahead = index > history.index, shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return VStack(spacing: 4) {
            PageLabel("\(index)", color: here ? EngineInk.click : Theme.tertiary, size: 11, strong: true, mono: true)
            PageLabel(page, color: ahead ? Theme.secondary : Theme.text, size: 12.5, strong: here)
            Text(verbatim: here ? lang.t("you are here", "você está aqui") : ahead ? lang.t("ahead", "à frente") : lang.t("behind", "atrás"))
                .font(Theme.scaled(10.5, scale: scale, maxFactor: 1.4))
                .foregroundStyle(here ? EngineInk.click : Theme.tertiary)
        }
        .padding(.horizontal, 11).padding(.vertical, 7)
        .background((here ? EngineInk.click : Theme.text).opacity(here ? 0.16 : ahead ? 0 : 0.06), in: shape)
        .overlay(shape.strokeBorder(here ? EngineInk.click : Theme.hairline, style: StrokeStyle(lineWidth: here ? 2 : 1, dash: ahead ? [4, 3] : [])))
        .accessibilityElement(children: .combine)
    }

    private func note(_ event: Event) -> String {
        switch event {
        case .start: lang.t("Four visits, and two steps back. Visit another page from here and see what happens to the two ahead.", "Quatro visitas, e duas voltas. Visite outra página daqui e veja o que acontece com as duas da frente.")
        case .back: lang.t("Going back only moves the place. Nothing leaves the list.", "Voltar só muda o lugar. Nada sai da lista.")
        case .forward: lang.t("Going forward is possible because the page was still in the list.", "Dá para avançar porque a página ainda estava na lista.")
        case .visit: lang.t("Nothing was ahead, and the new page goes to the end.", "Não havia nada à frente, e a página nova entra no fim.")
        case .full: lang.t("The figure holds \(Self.limit) visits, and the last one is open. Go back one step and you can visit again.", "Na figura cabem \(Self.limit) visitas, e a última está aberta. Volte um passo e dá para visitar de novo.")
        case .cut: lang.t("The visit **cut** what was ahead, and only then added the page.", "A visita **cortou** o que estava à frente, e só depois pôs a página nova.")
        }
    }
}
