import CodeUI
import LearnCore
import LearnUI
import SwiftUI

/// The figures of "Structs".
enum StructFigures: String, FigureGroup {
    case bytes = "struct-bytes"
    case order = "field-order"

    var body: some View {
        switch self {
        case .bytes: StructBytesFigure()
        case .order: FieldOrderFigure()
        }
    }
}

// MARK: - The 32 bytes of a user

/// Where each field of `Usuario { nome: String, acessos: u32, ativo: bool }` lands. The test
/// compares with rustc's `offset_of!`.
nonisolated enum UserBytes {
    static let name = 0, visits = 24, active = 28, fields = 29, size = 32
}

private struct StructBytesFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var padded = true

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Two users in a Vec", "Dois usuários num Vec"), selection: $padded, options: [
                (true, lang.t("as Rust does it", "como o Rust faz")), (false, lang.t("without the padding", "sem o enchimento")),
            ])
            WordGrid(size: (padded ? UserBytes.size : UserBytes.fields) * 2, blocks: blocks, rows: 8, height: 30).moves(padded)
            SameHeight(padded, among: [true, false]) { padded in
                FlowLayout(spacing: 12) {
                    ColorKey(lang.t("first user", "primeiro usuário"), RustInk.data)
                    ColorKey(lang.t("second user", "segundo usuário"), RustInk.second)
                    if padded { ColorKey(lang.t("padding", "enchimento"), nil) } else { ColorKey(lang.t("out of alignment", "fora do alinhamento"), Theme.fail) }
                }
            }
            FigureNote(padded ? notes[0] : notes[1], reserving: notes, lines: .center).frame(maxWidth: 560)
        }
    }

    private var blocks: [ByteBlock] {
        let first = user(0, at: 0, tint: RustInk.data)
        guard padded else { return first + crossing }
        return first + [padding(0, at: UserBytes.fields)] + user(1, at: UserBytes.size, tint: RustInk.second) + [padding(1, at: UserBytes.size + UserBytes.fields)]
    }

    private func user(_ index: Int, at start: Int, tint: Color) -> [ByteBlock] {
        [
            ByteBlock(lang.t("name: pointer, len, cap", "nome: ponteiro, len, cap"), at: start + UserBytes.name, count: 24, tint: tint, id: "\(index)-name"),
            ByteBlock("logins", at: start + UserBytes.visits, count: 4, tint: tint, id: "\(index)-visits"),
            ByteBlock("active", at: start + UserBytes.active, count: 1, tint: tint, id: "\(index)-active"),
        ]
    }

    private func padding(_ index: Int, at start: Int) -> ByteBlock {
        ByteBlock(lang.t("padding", "enchimento"), at: start, count: UserBytes.size - UserBytes.fields, tint: nil, id: "\(index)-padding")
    }

    /// The second user glued at byte 29: each of its 8-byte numbers ends up split across two rows.
    private var crossing: [ByteBlock] {
        return [
            ByteBlock("name", at: 29, count: 3, tint: Theme.fail, id: "1-name-a"),
            ByteBlock(lang.t("each number split in two", "cada número partido em dois"), at: 32, count: 16, tint: Theme.fail, id: "1-name"),
            ByteBlock("name", at: 48, count: 5, tint: Theme.fail, id: "1-name-b"),
            ByteBlock("logins", at: 53, count: 3, tint: RustInk.second, id: "1-visits"),
            ByteBlock("…ins", at: 56, count: 1, tint: RustInk.second, id: "1-visits-b"),
            ByteBlock("active", at: 57, count: 1, tint: RustInk.second, id: "1-active"),
        ]
    }

    private var notes: [String] {
        [
            lang.t("Each line is 8 bytes. The fields take 29, and the struct takes 32, so the second one starts at a multiple of 8. Its `String` is as well placed as the first one's.",
                   "Cada linha são 8 bytes. Os campos ocupam 29, e a struct ocupa 32, para o segundo começar num múltiplo de 8. O `String` dele fica tão bem colocado quanto o do primeiro."),
            lang.t("The second one would start at byte 29. Its pointer would have a piece on each line, and the processor might need two reads to put it together.",
                   "O segundo começaria no byte 29. O ponteiro dele teria um pedaço em cada linha, e o processador poderia precisar de duas leituras para juntá-lo."),
        ]
    }
}

// MARK: - The order of the fields

/// The three-field struct in any order, as C stores it and as this rustc stores it. The test
/// measures all six orders.
nonisolated struct FieldOrder: Equatable {
    static let types = ["a": ("u8", 1), "b": ("u64", 8), "c": ("u8", 1)]

    var order = ["a", "b", "c"]
    var asC = true

    /// In C, the written order. Rust puts the largest first and keeps the order of the others.
    var placed: [String] { asC ? order : order.filter { $0 == "b" } + order.filter { $0 != "b" } }

    var layout: StructLayout {
        let lines = placed.map { "\($0): \(Self.types[$0]!.0) \(Self.types[$0]!.1)" }
        return try! StructLayout.parse("--- S\n" + lines.joined(separator: "\n"))[0]
    }

    /// The empty stretches: where they start and how many bytes they have.
    var gaps: [(at: Int, count: Int)] {
        var at = 0
        var gaps: [(at: Int, count: Int)] = []
        for field in layout.fields {
            if field.offset > at { gaps.append((at, field.offset - at)) }
            at = field.offset + field.size
        }
        if at < layout.size { gaps.append((at, layout.size - at)) }
        return gaps
    }
}

private struct FieldOrderFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var fields = FieldOrder()

    var body: some View {
        let layout = fields.layout
        VStack(spacing: 14) {
            FigurePicker(label: lang.t("Rule", "Regra"), selection: $fields.asC, options: [
                (true, "#[repr(C)]"), (false, lang.t("Rust's own", "a do Rust")),
            ])
            HStack(spacing: 6) {
                ForEach(Array(fields.order.enumerated()), id: \.element) { index, name in
                    if index > 0 {
                        Button { fields.order.swapAt(index - 1, index) } label: { Image(systemName: "arrow.left.arrow.right") }
                            .figureControls()
                            .accessibilityLabel(lang.t("Swap \(fields.order[index - 1]) and \(name)", "Trocar \(fields.order[index - 1]) e \(name)"))
                    }
                    CodeLabel("\(name): \(FieldOrder.types[name]!.0)", size: 13, strong: true)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .inkBox(tint(name))
                }
            }
            .fixedSize()
            WordGrid(size: layout.size, blocks: layout.fields.map { ByteBlock("\($0.name)", at: $0.offset, count: $0.size, tint: tint($0.name)) }
                + fields.gaps.enumerated().map { ByteBlock(lang.t("padding", "enchimento"), at: $1.at, count: $1.count, tint: nil, id: "gap\($0)") }, rows: 3, height: 34)
            HStack(spacing: 10) {
                ValueChip(name: lang.t("fields", "campos"), value: "10 bytes", tint: Theme.secondary)
                ValueChip(name: "struct", value: "\(layout.size) bytes", tint: layout.size > 16 ? Theme.fail : Theme.pass)
            }
            FigureNote(note, reserving: notes, lines: .center).frame(maxWidth: 560)
        }
        .moves(fields)
    }

    private func tint(_ name: String) -> Color {
        switch name {
        case "a": RustInk.data
        case "b": RustInk.second
        default: RustInk.tag
        }
    }

    private var note: String { fields.asC ? (fields.layout.size > 16 ? notes[0] : notes[1]) : notes[2] }

    private var notes: [String] {
        [
            lang.t("In the order written, `b` has to wait for the next multiple of 8, and the last field drags seven more empty bytes behind it. Swap the fields.",
                   "Na ordem escrita, o `b` tem de esperar o próximo múltiplo de 8, e o último campo arrasta mais sete bytes vazios. Troque os campos de lugar."),
            lang.t("With the two small ones side by side, they share the same 8 bytes. In C, you are the one who has to think of this.",
                   "Com os dois pequenos lado a lado, eles dividem os mesmos 8 bytes. Em C, é você quem tem de pensar nisso."),
            lang.t("Whatever the order you write, this `rustc` puts the largest field first: always 16 bytes. The language does not promise that order.",
                   "Seja qual for a ordem escrita, este `rustc` põe o campo maior primeiro: sempre 16 bytes. A linguagem não promete essa ordem."),
        ]
    }
}
