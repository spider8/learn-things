import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// A row of the `bad` table, eight bytes per line, which is the alignment step. The user changes
/// the column order and watches the holes open and close.
struct TupleLayoutFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var columns = TupleLayout.bad
    @State private var nulls: Set<String> = []
    @Namespace private var space

    private static let ninth = TupleLayout.Column.bool("i")
    /// The longest tuple: the nine columns in the worst order.
    private static let tallest = 9

    var body: some View {
        let layout = TupleLayout(columns, nulls: nulls)
        VStack(spacing: 14) {
            FlowLayout(spacing: 12) {
                FigurePicker(label: lang.t("Column order", "Ordem das colunas"), selection: order, options: [
                    (Order.bad, "bad"), (.good, "good"), (.own, lang.t("yours", "a sua")),
                ])
                FigureCheck(lang.t("A ninth column, `i boolean`", "Uma nona coluna, `i boolean`"), isOn: extra)
            }
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 26) { list; bytes(layout) }
                VStack(spacing: 16) { list; bytes(layout) }
            }
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("tuple", "tupla"), value: "\(layout.bytes)", tint: Theme.text)
                ValueChip(name: lang.t("occupies", "ocupa"), value: "\(layout.occupied)", tint: Theme.text)
                ValueChip(name: lang.t("gaps", "buracos"), value: "\(layout.padding)", tint: layout.padding > 0 ? Theme.warn : Theme.pass)
                ValueChip(name: lang.t("per page", "por página"), value: "\(layout.perPage)", tint: Theme.text)
                ValueChip(name: lang.t("20,000 rows", "20.000 linhas"), value: lang.t("\(layout.pages(rows: 20_000)) pages", "\(layout.pages(rows: 20_000)) páginas"), tint: TokenPalette.identifier)
            }
            FigureNote(note(layout), reserving: notes, lines: .center).frame(maxWidth: 560)
        }
    }

    // MARK: the order

    private enum Order { case bad, good, own }

    private var order: Binding<Order> {
        Binding {
            let eight = columns.filter { $0 != Self.ninth }
            return eight == TupleLayout.bad ? .bad : eight == TupleLayout.good ? .good : .own
        } set: { new in
            guard new != .own else { return }
            change { columns = (new == .bad ? TupleLayout.bad : TupleLayout.good) + (extra.wrappedValue ? [Self.ninth] : []) }
        }
    }

    private var extra: Binding<Bool> {
        Binding { columns.contains(Self.ninth) } set: { on in
            change {
                if on { columns.append(Self.ninth) } else { columns.removeAll { $0 == Self.ninth }; nulls.remove(Self.ninth.name) }
            }
        }
    }

    private func change(_ edit: () -> Void) { withAnimation(still ? nil : .smooth(duration: 0.4), edit) }

    private var list: some View {
        let s = scale.figureScale
        return VStack(alignment: .leading, spacing: 3) {
            FigureTitle(lang.t("Columns, in the order of CREATE TABLE", "Colunas, na ordem do CREATE TABLE"), color: Theme.secondary)
                .padding(.bottom, 3)
            ForEach(Array(columns.enumerated()), id: \.element) { i, column in
                let null = nulls.contains(column.name), tint = Self.tint(column)
                HStack(spacing: 7) {
                    Text(column.name).fontWeight(.bold).foregroundStyle(null ? Theme.tertiary : tint).frame(width: 14 * s)
                    Text(column.type).foregroundStyle(null ? Theme.tertiary : Theme.text).strikethrough(null)
                    Spacer(minLength: 4)
                    Toggle("NULL", isOn: Binding { null } set: { on in change { if on { nulls.insert(column.name) } else { nulls.remove(column.name) } } })
                        .toggleStyle(.button)
                        .accessibilityLabel(lang.t("\(column.name) is NULL", "\(column.name) é NULL"))
                    ControlGroup {
                        Button { change { columns.swapAt(i, i - 1) } } label: { Image(systemName: "chevron.up") }
                            .disabled(i == 0)
                            .accessibilityLabel(lang.t("Move \(column.name) up", "Subir \(column.name)"))
                        Button { change { columns.swapAt(i, i + 1) } } label: { Image(systemName: "chevron.down") }
                            .disabled(i == columns.count - 1)
                            .accessibilityLabel(lang.t("Move \(column.name) down", "Descer \(column.name)"))
                    }
                    .fixedSize()
                }
                .figureControls(from: .mini)
                .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, design: .monospaced))
                .frame(height: 22 * s)
            }
        }
        .frame(width: 282 * s)
    }

    // MARK: the bytes

    private func bytes(_ layout: TupleLayout) -> some View {
        let s = scale.figureScale, cell = CGSize(width: 27 * s, height: 19 * s), gap: CGFloat = 2
        let row = cell.height + gap, width = cell.width * 8 + gap * 7
        func origin(_ byte: Int) -> CGPoint {
            // The header takes a single line, and the data starts on the second.
            let data = byte - layout.header
            return CGPoint(x: CGFloat(data % 8) * (cell.width + gap), y: CGFloat(data / 8 + 1) * row + 4 * s)
        }
        return VStack(alignment: .leading, spacing: 6) {
            FigureTitle(lang.t("The data, 8 bytes per row", "Os dados, 8 bytes por fileira"), color: Theme.secondary)
            ZStack(alignment: .topLeading) {
                ForEach(layout.slots.filter { $0.padding > 0 }, id: \.column) { slot in
                    let at = origin(slot.start - slot.padding)
                    hole(CGSize(width: CGFloat(slot.padding) * (cell.width + gap) - gap, height: cell.height)).offset(x: at.x, y: at.y)
                }
                if layout.occupied > layout.bytes {
                    let at = origin(layout.bytes), rest = layout.occupied - layout.bytes
                    hole(CGSize(width: CGFloat(rest) * (cell.width + gap) - gap, height: cell.height)).opacity(0.55).offset(x: at.x, y: at.y)
                }
                block(lang.t("header, \(layout.header) bytes", "cabeçalho, \(layout.header) bytes"), tint: layout.header > 24 ? Theme.warn : Theme.secondary, size: CGSize(width: width, height: cell.height))
                ForEach(layout.slots, id: \.column) { slot in
                    let at = origin(slot.start), size = slot.column.size
                    block(slot.column.name, tint: Self.tint(slot.column), size: CGSize(width: CGFloat(size) * (cell.width + gap) - gap, height: cell.height))
                        .offset(x: at.x, y: at.y)
                }
            }
            .frame(width: width, height: CGFloat(Self.tallest + 1) * row + 4 * s, alignment: .topLeading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lang.t("Bytes of the tuple", "Bytes da tupla"))
        .accessibilityValue(layout.slots.map { slot in
            (slot.padding > 0 ? lang.t("\(slot.padding) of padding, ", "\(slot.padding) de enchimento, ") : "")
                + lang.t("\(slot.column.name) at byte \(slot.start)", "\(slot.column.name) no byte \(slot.start)")
        }.joined(separator: "; "))
    }

    private func block(_ text: String, tint: Color, size: CGSize) -> some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        return Text(text)
            .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.4, weight: .semibold, design: text.count == 1 ? .monospaced : .default))
            .foregroundStyle(Theme.text)
            .frame(width: size.width, height: size.height)
            .background(tint.opacity(0.28), in: shape)
            .overlay(shape.strokeBorder(tint.opacity(0.75)))
    }

    private func hole(_ size: CGSize) -> some View {
        Stripes(tint: Theme.tertiary, spacing: 6)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .frame(width: size.width, height: size.height)
            .transition(.opacity)
    }

    /// The color is that of the alignment, not of the type.
    private static func tint(_ column: TupleLayout.Column) -> Color {
        switch column.alignment {
        case 8: TokenPalette.identifier
        case 2: TokenPalette.type
        default: TokenPalette.op
        }
    }

    private var notes: [String] {
        [lang.t("Each `bigint` waits for the next multiple of 8, and the `boolean` before it leaves 7 empty bytes. Move the columns and watch the stripes.",
                "Cada `bigint` espera o próximo múltiplo de 8, e o `boolean` antes dele deixa 7 bytes vazios. Mude as colunas de lugar e observe as listras."),
         lang.t("No gap between columns: from the largest alignment to the smallest, each one ends where the next can start. The last 3 bytes only round the tuple to 64, and no order takes them away.",
                "Nenhum buraco entre as colunas: do maior alinhamento ao menor, cada uma termina onde a próxima pode começar. Os 3 bytes do fim só arredondam a tupla para 64, e nenhuma ordem os tira."),
         lang.t("A `NULL` takes no space in the data. The bitmap fits in the byte that was left over in the header, and it stays at 24.",
                "Um `NULL` não ocupa lugar nos dados. O bitmap cabe no byte que sobrava no cabeçalho, e ele continua em 24."),
         lang.t("With nine columns the bitmap needs 2 bytes: 23 + 2 = 25, and the header jumps to 32. One `NULL` is enough for the 8 extra bytes.",
                "Com nove colunas o bitmap precisa de 2 bytes: 23 + 2 = 25, e o cabeçalho pula para 32. Basta um `NULL` para os 8 bytes a mais."),
         lang.t("Still no gap: the ninth column took one of the 3 bytes that only rounded the tuple, and the row occupies the same 64.",
                "Continua sem buraco: a nona coluna usou um dos 3 bytes que só arredondavam a tupla, e a linha ocupa os mesmos 64.")]
    }

    private func note(_ layout: TupleLayout) -> String {
        layout.header > 24 ? notes[3] : !nulls.isEmpty ? notes[2] : layout.padding == 0 ? (columns.count == 8 ? notes[1] : notes[4]) : notes[0]
    }
}
