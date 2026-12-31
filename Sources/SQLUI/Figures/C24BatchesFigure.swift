import LearnCore
import LearnUI
import SQLCore
import SwiftUI

/// Twelve customers split into batches by the hash bits, and two orders that arrive later.
struct HashBatchesFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var setting = HashBatches.kB64

    /// The order that has to wait: the first customer that isn't in batch 0.
    private var late: Int? { HashBatches.customers.first { setting.batch($0) != 0 } }

    var body: some View {
        VStack(spacing: 14) {
            FigurePicker(label: "work_mem", selection: $setting, options: HashBatches.allCases.map { ($0, $0.workMem) })
            FigureSteps(notes: notes, pace: .milliseconds(2800)) { step in BatchesStage(setting: setting, step: step, late: late) }
                .id(setting)
        }
    }

    private var notes: [String] {
        let first = lang.t("The hash of each customer is always the same number. The low \(setting.bucketBits) bits choose the bucket", "O hash de cada cliente é sempre o mesmo número. Os \(setting.bucketBits) bits baixos escolhem o balde")
        guard let late else {
            return [first + lang.t(". There's only one batch, and no bit is needed for it.", ". Há um lote só, e nenhum bit é gasto com ele."),
                    lang.t("The build fits in memory, and all the customers are in the hash table.", "O build cabe na memória, e todos os clientes estão na tabela hash."),
                    lang.t("The order of customer 8 finds its pair right away, and so will any other. **Nothing** goes to disk.", "O pedido do cliente 8 acha o par na hora, e assim será com qualquer outro. **Nada** vai ao disco.")]
        }
        let batch = setting.batch(late)
        return [first + lang.t(", and the next \(setting.batchBits == 1 ? "one chooses" : "\(setting.batchBits) choose") the batch.", ", e \(setting.batchBits == 1 ? "o seguinte escolhe" : "os \(setting.batchBits) seguintes escolhem") o lote."),
                lang.t("Build: only batch 0 stays in memory. The other customers go to disk, each into the file of its batch.", "Build: só o lote 0 fica na memória. Os outros clientes vão ao disco, cada um para o arquivo do seu lote."),
                lang.t("Probe: an order of customer 8 arrives. It's from batch 0 and finds its pair **right away**.", "Probe: chega um pedido do cliente 8. Ele é do lote 0 e acha o par **na hora**."),
                lang.t("An order of customer \(late) arrives. Its pair is on disk, so the order **goes too**, to the file of batch \(batch).", "Chega um pedido do cliente \(late). O par dele está no disco, e o pedido **vai também**, para o arquivo do lote \(batch)."),
                lang.t("Batch 0 is over. The memory is emptied, and when the turn of batch \(batch) comes, its customers are loaded.", "O lote 0 acabou. A memória é esvaziada e, quando chega a vez do lote \(batch), os clientes dele são carregados."),
                lang.t("The order that was waiting is read back and finds its pair. It cost a write and a read on **each side**.", "O pedido que esperava é lido de volta e acha o par. Custou uma gravação e uma leitura de **cada lado**.")]
    }
}

private struct BatchesStage: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.textScale) private var scale
    @State private var width: CGFloat = 560
    let setting: HashBatches
    let step: Int
    let late: Int?

    private var k: CGFloat { scale.figureScale }
    private var current: Int { step >= 4 ? setting.batch(late ?? 0) : 0 }
    private var chip: CGSize { CGSize(width: 24 * k, height: 22 * k) }
    private var boxTop: CGFloat { 34 * k }
    private var memoryHeight: CGFloat { 50 * k }
    private var filesTop: CGFloat { boxTop + memoryHeight + 14 * k }
    /// In the narrow column the order doesn't fit beside the batch name and gets a line of its own.
    private var narrow: Bool { width < 530 * k }
    private var fileHeight: CGFloat { (narrow ? 70 : 48) * k }
    private var columns: Int { min(4, max(1, setting.batches - 1)) }
    private var fileWidth: CGFloat { (width - 8 * CGFloat(columns - 1)) / CGFloat(columns) }

    var body: some View {
        VStack(spacing: 12) {
            scene
            bits
            FlowLayout(spacing: 8) {
                ValueChip(name: lang.t("batches", "lotes"), value: "\(setting.batches)", tint: TokenPalette.type)
                ValueChip(name: lang.t("memory", "memória"), value: "\(Numbers.integer(setting.memory, language: lang)) kB", tint: TokenPalette.identifier)
                ValueChip(name: lang.t("temporary pages", "páginas temporárias"), value: "\(setting.temporaryPages)", tint: setting.temporaryPages == 0 ? Theme.pass : Theme.warn)
            }
        }
    }

    private var scene: some View {
        ZStack(alignment: .topLeading) {
            container(lang.t(setting.batches == 1 ? "memory" : "memory: batch \(current)", setting.batches == 1 ? "memória" : "memória: lote \(current)"), TokenPalette.identifier, filled: step > 0).framed(memory)
            ForEach(1..<8, id: \.self) { batch in
                container(lang.t("batch \(batch)", "lote \(batch)"), Theme.warn, filled: false).framed(file(batch)).opacity(batch < setting.batches ? 1 : 0).accessibilityHidden(batch >= setting.batches)
            }
            ForEach(HashBatches.customers, id: \.self) { customer in
                SceneCell(text: "\(customer)", tint: TokenPalette.identifier, look: faded(customer) ? .ghost : .plain).framed(CGRect(origin: position(customer), size: chip))
                    .accessibilityLabel(lang.t("customer \(customer), batch \(setting.batch(customer))", "cliente \(customer), lote \(setting.batch(customer))"))
            }
            if step == 2 { order(8, matched: true).framed(orderRect(8)) }
            if let late, step >= 3 { order(late, matched: step == 5).framed(orderRect(late)) }
        }
        .frame(maxWidth: 560 * k)
        .frame(height: filesTop + 2 * fileHeight + 8 * k)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private var memory: CGRect { CGRect(x: 0, y: boxTop, width: width, height: memoryHeight) }
    private func file(_ batch: Int) -> CGRect {
        CGRect(x: CGFloat((batch - 1) % columns) * (fileWidth + 8), y: filesTop + CGFloat((batch - 1) / columns) * (fileHeight + 8 * k), width: fileWidth, height: fileHeight)
    }

    private func inMemory(_ customer: Int) -> Bool { setting.batch(customer) == current }
    /// Once batch 0 is done, its customers leave memory.
    private func faded(_ customer: Int) -> Bool { step >= 4 && setting.batch(customer) == 0 && current != 0 }

    private func position(_ customer: Int) -> CGPoint {
        if step == 0 || faded(customer) {
            let gap = min(6 * k, (width - 12 * chip.width) / 11)
            return CGPoint(x: (width - 12 * chip.width - 11 * gap) / 2 + CGFloat(customer - 1) * (chip.width + gap), y: 2)
        }
        let batch = setting.batch(customer), order = CGFloat(HashBatches.customers.filter { setting.batch($0) == batch }.firstIndex(of: customer)!)
        let box = inMemory(customer) ? memory : file(batch)
        let gap = inMemory(customer) ? 4 : min(3, (fileWidth - 8 - 3 * chip.width) / 2)
        return CGPoint(x: box.minX + 4 + order * (chip.width + gap), y: box.maxY - chip.height - 4)
    }

    private func orderRect(_ customer: Int) -> CGRect {
        let size = CGSize(width: 74 * k, height: 20 * k), home = inMemory(customer) ? memory : file(setting.batch(customer))
        return CGRect(x: home.maxX - size.width - 4, y: inMemory(customer) ? home.minY + 3 : home.minY + (narrow ? 22 * k : 3), width: size.width, height: size.height)
    }

    private func order(_ customer: Int, matched: Bool) -> some View {
        SceneCell(text: lang.t("order: \(customer)", "pedido: \(customer)"), tint: matched ? Theme.pass : TokenPalette.op, look: .lit)
            .accessibilityValue(matched ? lang.t("found its pair", "achou o par") : lang.t("waiting on disk", "esperando no disco"))
    }

    private func container(_ name: String, _ tint: Color, filled: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return shape.fill(tint.opacity(filled ? 0.12 : 0.05)).overlay(shape.strokeBorder(tint.opacity(0.55), style: StrokeStyle(lineWidth: 1, dash: filled ? [] : [4, 3])))
            .overlay(alignment: .topLeading) {
                Text(name).font(.system(size: max(10.5 * k, Theme.minimumSize), weight: .semibold)).foregroundStyle(tint).padding(.leading, 6).padding(.top, 3)
            }
    }

    /// The low 16 bits of the focused customer's hash, with the bucket in one color and the batch in another.
    private var bits: some View {
        let customer = step == 2 || late == nil ? 8 : late!
        let hash = UInt32(bitPattern: PostgresHash.int4(customer))
        return VStack(spacing: 4) {
            HStack(spacing: 2) {
                ForEach((0..<16).reversed(), id: \.self) { bit in
                    let tint = bit < setting.bucketBits ? TokenPalette.identifier : bit < setting.bucketBits + setting.batchBits ? TokenPalette.type : Theme.tertiary
                    Text(verbatim: hash >> UInt32(bit) & 1 == 1 ? "1" : "0")
                        .font(.system(size: max(12 * k, 11), weight: .semibold, design: .monospaced)).foregroundStyle(Theme.text)
                        .frame(width: 17 * k, height: 20 * k)
                        .background(tint.opacity(0.25), in: RoundedRectangle(cornerRadius: 3))
                }
            }
            HStack(spacing: 14) {
                Text(lang.t("customer \(customer)", "cliente \(customer)")).foregroundStyle(Theme.secondary)
                if setting.batches > 1 { Text(lang.t("batch \(setting.batch(customer))", "lote \(setting.batch(customer))")).foregroundStyle(TokenPalette.type) }
                Text(lang.t("bucket \(setting.bucket(customer))", "balde \(setting.bucket(customer))")).foregroundStyle(TokenPalette.identifier)
            }
            .font(.system(size: max(11.5 * k, Theme.minimumSize), weight: .semibold))
        }
        .accessibilityElement(children: .combine)
    }
}
