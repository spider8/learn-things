import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Os três portões por que passa um valor grande, a tupla que sobra e os pedaços que cada consulta lê.
struct ToastPathFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var document = 6
    @State private var strategy = ToastPath.Strategy.extended
    @State private var query = ToastPath.Query.everything

    private var path: ToastPath { ToastPath(ToastPath.documents[document - 1], strategy: strategy) }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                FigurePicker(label: lang.t("Document", "Documento"), selection: $document, options: [
                    (2, lang.t("2: 3 KB repeated", "2: 3 KB repetidos")), (3, lang.t("3: 10 KB repeated", "3: 10 KB repetidos")), (4, lang.t("4: 1.9 KB", "4: 1,9 KB")), (5, "5: 6 KB"), (6, "6: 64 KB"),
                ])
                FigurePicker(label: lang.t("Strategy", "Estratégia"), selection: $strategy, options: ToastPath.Strategy.allCases.map { ($0, $0.rawValue) })
            }
            VStack(alignment: .leading, spacing: 6) {
                ForEach(0..<3, id: \.self) { gate($0) }
            }
            .frame(maxWidth: 540)
            result
            VStack(spacing: 8) {
                FigureTitle(lang.t("What each query reads from the TOAST table", "O que cada consulta lê da tabela TOAST"), color: Theme.secondary)
                FigurePicker(label: lang.t("Query", "Consulta"), selection: $query, options: [
                    (.title, "SELECT titulo"), (.start, "substring(corpo, 1, 100)"), (.everything, "SELECT *"),
                ])
                FigureNote(reading, reserving: [longest], lines: .center).frame(maxWidth: 520)
            }
        }
        .animation(still ? nil : .smooth(duration: 0.35), value: path)
        .animation(still ? nil : .smooth(duration: 0.25), value: query)
    }

    // MARK: os portões

    private enum Answer { case yes, no, skipped }

    private func gate(_ index: Int) -> some View {
        let path = path, (question, answer, why) = gateText(index, path)
        let tint = switch answer { case .yes: TokenPalette.identifier; case .no: Theme.secondary; case .skipped: Theme.tertiary }
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            StageNumber(number: index + 1)
            VStack(alignment: .leading, spacing: 2) {
                FigureTitle(question)
                FigureNote(why)
            }
            Spacer(minLength: 6)
            Text(answer == .yes ? lang.t("yes", "sim") : answer == .no ? lang.t("no", "não") : "")
                .font(Theme.scaled(12.5, scale: scale, maxFactor: 1.4, weight: .bold))
                .foregroundStyle(tint)
                .frame(minWidth: 34 * scale.figureScale)
        }
        .opacity(answer == .skipped ? 0.45 : 1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func gateText(_ index: Int, _ path: ToastPath) -> (String, Answer, String) {
        let raw = lang.number(path.raw)
        switch index {
        case 0:
            return (lang.t("Is the tuple over 2,032 bytes?", "A tupla passa de 2.032 bytes?"), path.ending == .untouched ? .no : .yes,
                    lang.t("With the whole value inside, it has \(raw).", "Com o valor inteiro dentro, ela tem \(raw)."))
        case 1:
            let question = lang.t("Compressed, does it fit?", "Comprimida, ela cabe?")
            if path.ending == .untouched { return (question, .skipped, lang.t("Nobody even tries.", "Ninguém nem tenta.")) }
            if strategy == .external { return (question, .skipped, lang.t("`EXTERNAL` doesn't compress.", "`EXTERNAL` não comprime.")) }
            if path.ending == .compressed {
                return (question, .yes, lang.t("The value goes from \(lang.number(path.document.body)) to \(lang.number(path.stored)) bytes.", "O valor vai de \(lang.number(path.document.body)) para \(lang.number(path.stored)) bytes."))
            }
            return (question, .no, lang.t("`md5` text doesn't shrink by 25%, and `pglz` gives up.", "Texto de `md5` não encolhe 25%, e o `pglz` desiste."))
        default:
            let question = lang.t("Does the value leave?", "O valor vai para fora?")
            switch path.ending {
            case .untouched, .compressed: return (question, .skipped, lang.t("It isn't necessary.", "Não é preciso."))
            case .outside:
                return (question, .yes, strategy == .main
                    ? lang.t("`MAIN` avoids it, but it wouldn't fit in a whole page. \(lang.many(path.chunks, "piece", "pieces", "pedaço", "pedaços")).", "`MAIN` evita, mas ele não caberia nem numa página inteira. \(lang.many(path.chunks, "piece", "pieces", "pedaço", "pedaços")).")
                    : lang.t("In \(lang.many(path.chunks, "piece", "pieces", "pedaço", "pedaços")) of up to 1,996 bytes.", "Em \(lang.many(path.chunks, "piece", "pieces", "pedaço", "pedaços")) de até 1.996 bytes."))
            case .inline: return (question, .no, lang.t("`MAIN` keeps it while the tuple fits in a page.", "`MAIN` o mantém enquanto a tupla couber numa página."))
            }
        }
    }

    // MARK: o que foi gravado

    private var result: some View {
        let s = scale.figureScale, path = path, read = path.chunksRead(by: query)
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 22) { tuple(path); chunks(path, read: read).frame(width: 250 * s, alignment: .leading) }
            VStack(alignment: .leading, spacing: 12) { tuple(path); chunks(path, read: read).frame(width: 250 * s, alignment: .leading) }
        }
    }

    private func tuple(_ path: ToastPath) -> some View {
        let s = scale.figureScale, shape = RoundedRectangle(cornerRadius: Theme.rowRadius, style: .continuous)
        // A largura do corpo na tupla é a parte que ele ocupa; abaixo de um mínimo, só cabe o contorno.
        let body = path.ending == .outside ? ToastPath.pointer : path.stored
        let width = 200 * s, share = min(max(CGFloat(body) / CGFloat(path.tuple), 0.48), 0.76)
        let tint = path.ending == .outside ? Theme.warn : TokenPalette.identifier
        return VStack(alignment: .leading, spacing: 6) {
            FigureTitle(lang.t("Tuple in docs: \(lang.number(path.tuple)) bytes", "Tupla em docs: \(lang.number(path.tuple)) bytes"), color: Theme.secondary)
            HStack(spacing: 2) {
                Text(lang.t("rest", "resto")).frame(width: width * (1 - share), height: 34 * s).background(Theme.tertiary.opacity(0.2), in: shape)
                Text(path.ending == .outside ? lang.t("pointer, 18", "ponteiro, 18") : "corpo, \(lang.number(path.stored))")
                    .frame(width: width * share, height: 34 * s)
                    .background(tint.opacity(0.28), in: shape)
                    .overlay(shape.strokeBorder(tint.opacity(0.7)))
            }
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .medium))
            .foregroundStyle(Theme.text)
            .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    private func chunks(_ path: ToastPath, read: Int) -> some View {
        let s = scale.figureScale, side = CGSize(width: 11 * s, height: 14 * s)
        return VStack(alignment: .leading, spacing: 6) {
            FigureTitle(path.chunks == 0 ? lang.t("TOAST table: nothing", "Tabela TOAST: nada") : lang.t("TOAST table: \(lang.many(path.chunks, "piece", "pieces", "pedaço", "pedaços"))", "Tabela TOAST: \(lang.many(path.chunks, "piece", "pieces", "pedaço", "pedaços"))"), color: Theme.secondary)
            FlowLayout(spacing: 3) {
                ForEach(0..<max(path.chunks, 1), id: \.self) { i in
                    let shape = RoundedRectangle(cornerRadius: 3, style: .continuous)
                    shape.fill(Theme.warn.opacity(i < read ? 0.8 : 0.12))
                        .overlay(shape.strokeBorder(Theme.warn.opacity(0.6)))
                        .frame(width: side.width, height: side.height)
                        .opacity(path.chunks == 0 ? 0 : 1)
                }
            }
            // Os 33 pedaços do maior documento ocupam duas fileiras.
            .frame(height: 2 * side.height + 3, alignment: .topLeading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("TOAST table: \(lang.many(path.chunks, "piece", "pieces", "pedaço", "pedaços")), \(read) read", "Tabela TOAST: \(lang.many(path.chunks, "piece", "pieces", "pedaço", "pedaços")), \(read) \(read == 1 ? "lido" : "lidos")"))
    }

    private var longest: String {
        lang.t("Reads 1 piece of 33: with no compression, the server knows in which piece byte 1 is. A compressed value would have to come whole.",
               "Lê 1 pedaço de 33: sem compressão, o servidor sabe em que pedaço está o byte 1. Um valor comprimido teria de vir inteiro.")
    }

    private var reading: String {
        let path = path, read = path.chunksRead(by: query)
        if path.chunks == 0 { return lang.t("Nothing to read there: the value is in the tuple itself, and every query that reads the row carries it along.", "Nada a ler lá: o valor está na própria tupla, e toda consulta que lê a linha o carrega junto.") }
        switch query {
        case .title: return lang.t("Reads no piece: the column wasn't asked for, and the row that travels is the small one.", "Não lê nenhum pedaço: a coluna não foi pedida, e a linha que anda é a pequena.")
        case .start: return lang.t("Reads 1 piece of \(path.chunks): with no compression, the server knows in which piece byte 1 is. A compressed value would have to come whole.",
                                   "Lê 1 pedaço de \(path.chunks): sem compressão, o servidor sabe em que pedaço está o byte 1. Um valor comprimido teria de vir inteiro.")
        case .everything: return lang.t("Reads \(read == 1 ? "the only piece, through the index of the TOAST table." : "the \(read) pieces, through the index of the TOAST table, and glues them together.")", "Lê \(read == 1 ? "o único pedaço, pelo índice da tabela TOAST." : "os \(read) pedaços, pelo índice da tabela TOAST, e os junta.")")
        }
    }
}
