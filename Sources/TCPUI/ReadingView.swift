import LearnCore
import LearnUI
import SwiftUI
import TCPCore

/// A chapter (Fundamentals or HTTP from scratch), set in a 600 pt serif reading column (~70 characters per line)
/// with code blocks expanding to 780 pt for clear horizontal readability.
struct ReadingView: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let reading: Reading

    private enum Segment: Identifiable {
        case prose(id: Int, text: String)
        case code(id: Int, body: String)

        var id: Int {
            switch self {
            case .prose(let id, _), .code(let id, _): id
            }
        }
    }

    var body: some View {
        let chapters = app.chapters(with: reading)
        let index = chapters.firstIndex(of: reading) ?? 0
        let segments = Self.segments(reading.text)
        let sidePadding: CGFloat = scale >= 1.5 ? 24 : 36
        let measure = Theme.measure * scale
        let codeWidth = 780 * scale
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .center, spacing: 0) {
                    header(index)
                        .frame(maxWidth: measure, alignment: .leading)
                    Divider()
                        .frame(maxWidth: measure)
                        .padding(.top, 24 * scale)
                        .padding(.bottom, 26 * scale)
                    ForEach(Array(segments.enumerated()), id: \.element.id) { idx, segment in
                        switch segment {
                        case .prose(_, let chunk):
                            MarkdownText(text: chunk, size: 17, design: .serif, leading: 0.42)
                                .frame(maxWidth: measure, alignment: .leading)
                                .padding(.top, proseGap(index: idx, chunk: chunk))
                        case .code(_, let body):
                            ReadingCodeBlock(code: body, size: 17 * scale)
                                .frame(maxWidth: codeWidth, alignment: .leading)
                                .padding(.top, idx == 0 ? 0 : 18 * scale)
                        }
                    }
                    footer(index)
                        .frame(maxWidth: measure, alignment: .leading)
                }
                .padding(.horizontal, sidePadding)
                .padding(.top, 28)
                .padding(.bottom, 48)
                .frame(maxWidth: .infinity)
            }
            .scrollEdgeEffectStyle(.hard, for: .top)
            .toolbar { readToolbar }
            .onChange(of: app.readingJump) { _, heading in
                guard let heading else { return }
                withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo(heading, anchor: .top) }
                app.readingJump = nil
            }
        }
    }

    @ToolbarContentBuilder
    private var readToolbar: some ToolbarContent {
        let read = app.progress.isRead(reading.id)
        let label = read
            ? app.t("Mark as unread", "Desmarcar como lido")
            : app.t("Mark as read", "Marcar como lido")
        ToolbarSpacer(.flexible, placement: .primaryAction)
        ToolbarItem(placement: .primaryAction) {
            Button {
                app.progress.toggleRead(reading.id)
                if app.progress.isRead(reading.id) { app.study.read(Route.reading(reading.id).key) }
            } label: {
                Label(label, systemImage: read ? "checkmark.circle.fill" : "checkmark.circle")
                    .foregroundStyle(read ? AnyShapeStyle(Theme.pass) : AnyShapeStyle(.primary))
            }
            .labelStyle(.iconOnly)
            .accessibilityLabel(label)
            .help(label)
        }
    }

    private func proseGap(index: Int, chunk: String) -> CGFloat {
        guard index > 0 else { return 0 }
        let trimmed = chunk.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("## ") { return 17 * scale * 1.9 }
        return 17 * scale * 1.12
    }

    private static func segments(_ text: String) -> [Segment] {
        var result: [Segment] = []
        var proseLines: [String] = []
        var codeLines: [String]?
        var nextID = 0

        func flushProse() {
            let joined = proseLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !joined.isEmpty {
                result.append(.prose(id: nextID, text: joined))
                nextID += 1
            }
            proseLines = []
        }

        for line in text.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if var open = codeLines {
                if trimmed.hasPrefix("```") {
                    result.append(.code(id: nextID, body: open.joined(separator: "\n")))
                    nextID += 1
                    codeLines = nil
                } else {
                    open.append(line)
                    codeLines = open
                }
            } else if trimmed.hasPrefix("```") {
                flushProse()
                codeLines = []
            } else {
                proseLines.append(line)
            }
        }
        if let open = codeLines {
            result.append(.code(id: nextID, body: open.joined(separator: "\n")))
        } else {
            flushProse()
        }
        return result
    }

    private func header(_ index: Int) -> some View {
        let isHTTP = app.httpReadings.contains(reading)
        let count = app.chapters(with: reading).count
        let eyebrow = isHTTP
            ? app.t("HTTP from Scratch · \(index + 1) of \(count)", "HTTP do zero · \(index + 1) de \(count)")
            : app.t("Fundamentals · \(index + 1) of \(count)", "Fundamentos · \(index + 1) de \(count)")
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                LabelText(eyebrow, color: Theme.link)
                if app.progress.isRead(reading.id) {
                    Pill(text: app.t("Read", "Lido"), color: Theme.pass, symbol: "checkmark")
                }
            }
            .frame(minHeight: 20)
            Text(reading.title)
                .font(Theme.display(scale))
                .tracking(-0.4)
                .foregroundStyle(Theme.text)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 8 * scale)
            Text(reading.summary)
                .font(.system(size: 18 * scale, design: .serif).italic())
                .foregroundStyle(Theme.secondary)
                .lineSpacing(7 * scale)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16 * scale)
        }
    }

    /// End of the chapter: marks as read and shows clean content cards for previous/next chapters or building.
    private func footer(_ index: Int) -> some View {
        let chapters = app.chapters(with: reading)
        let isHTTP = app.httpReadings.contains(reading)
        let prev = index > 0 ? chapters[index - 1] : nil
        let next = index + 1 < chapters.count ? chapters[index + 1] : nil
        return VStack(alignment: .leading, spacing: 14) {
            Divider().padding(.top, 32 * scale)
            if next == nil {
                if isHTTP, let first = app.httpBook.checkpoints.first {
                    Text(app.t(
                        "End of the HTTP chapters. Now write the server, starting with the request line.",
                        "Fim dos capítulos do HTTP. Agora é escrever o servidor, começando pela linha de pedido."
                    ))
                    .font(.system(size: 15 * scale, design: .serif))
                    .foregroundStyle(Theme.secondary)
                    ChapterNavCard(
                        eyebrow: app.t("Start building", "Começar o HTTP"),
                        title: first.title,
                        symbol: "chevron.left.forwardslash.chevron.right",
                        trailing: true
                    ) { app.route = .checkpoint(first.id) }
                } else if let first = app.book.checkpoints.first {
                    Text(app.t(
                        "End of Fundamentals. Now build the stack, starting with the byte stream.",
                        "Fim dos Fundamentos. Agora é escrever a pilha, começando pela fila de bytes."
                    ))
                    .font(.system(size: 15 * scale, design: .serif))
                    .foregroundStyle(Theme.secondary)
                    ChapterNavCard(
                        eyebrow: app.t("Start building", "Começar a pilha"),
                        title: first.title,
                        symbol: "chevron.left.forwardslash.chevron.right",
                        trailing: true
                    ) { app.route = .checkpoint(first.id) }
                }
            }
            if prev != nil || next != nil {
                HStack(spacing: 12) {
                    if let prev {
                        ChapterNavCard(
                            eyebrow: app.t("Previous", "Anterior"),
                            title: prev.title,
                            symbol: "arrow.left",
                            trailing: false
                        ) { app.route = .reading(prev.id) }
                    } else {
                        Spacer(minLength: 0)
                    }
                    if let next {
                        ChapterNavCard(
                            eyebrow: app.t("Next", "Próximo"),
                            title: next.title,
                            symbol: "arrow.right",
                            trailing: true
                        ) { app.route = .reading(next.id) }
                    } else {
                        Spacer(minLength: 0)
                    }
                }
            }
        }
        // VStack is not lazy, so onAppear would fire immediately; mark read when scrolled into view.
        .onScrollVisibilityChange(threshold: 0.6) { visible in
            if visible {
                app.progress.markRead(reading.id)
                app.study.read(Route.reading(reading.id).key)
            }
        }
    }
}

private struct ReadingCodeBlock: View {
    let code: String
    let size: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.innerRadius, style: .continuous)
        ScrollView(.horizontal, showsIndicators: true) {
            Text(code)
                .font(.system(size: max(size * 0.76, Theme.minimumSize + 1), design: .monospaced))
                .foregroundStyle(Theme.text)
                .lineSpacing(3)
                .textSelection(.enabled)
                .fixedSize()
                .padding(14)
        }
        .horizontalScrollCue()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.fill, in: shape)
        .clipShape(shape)
        .overlay(shape.strokeBorder(Theme.hairline))
    }
}

private struct ChapterNavCard: View {
    @Environment(\.textScale) private var scale
    @State private var hovering = false
    let eyebrow: String
    let title: String
    let symbol: String
    let trailing: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if !trailing {
                    Image(systemName: symbol)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(hovering ? Theme.link : Theme.secondary)
                        .accessibilityHidden(true)
                }
                VStack(alignment: trailing ? .trailing : .leading, spacing: 3) {
                    LabelText(eyebrow, color: Theme.secondary)
                    Text(title)
                        .font(Theme.scaled(14, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(2)
                        .multilineTextAlignment(trailing ? .trailing : .leading)
                }
                .frame(maxWidth: .infinity, alignment: trailing ? .trailing : .leading)
                if trailing {
                    Image(systemName: symbol)
                        .font(.callout.weight(.semibold))
                        .foregroundStyle(hovering ? Theme.link : Theme.secondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: trailing ? .trailing : .leading)
            .card(radius: Theme.innerRadius, fill: hovering ? Theme.selection : Theme.fill)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .motionSafeAnimation(.easeOut(duration: 0.15), value: hovering)
    }
}

/// Chapter inspector: table of contents for this chapter and related checkpoints/lab shortcuts
/// instead of repeating the sidebar chapter list.
struct ReadingInspector: View {
    @Environment(CourseModel.self) private var app
    @Environment(\.textScale) private var scale
    let reading: Reading

    var body: some View {
        let headings = MarkdownText.blocks(reading.text).compactMap { block -> String? in
            if case .heading(let text) = block { text } else { nil }
        }
        let isHTTP = app.httpReadings.contains(reading)
        let related = relatedCheckpoints(isHTTP: isHTTP)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    LabelText(app.t("In this chapter", "Neste capítulo")).padding(.bottom, 4)
                    ForEach(Array(headings.enumerated()), id: \.offset) { idx, heading in
                        tocRow(heading, number: idx + 1) { app.readingJump = heading }
                    }
                }
                if !related.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        LabelText(app.t("Related pieces", "Peças relacionadas")).padding(.bottom, 2)
                        ForEach(related) { checkpoint in
                            checkpointRow(checkpoint)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    LabelText(app.t("Try it in the lab", "Experimente no laboratório")).padding(.bottom, 2)
                    if isHTTP {
                        labButton(
                            title: app.t("Open HTTP Client", "Abrir o Cliente HTTP"),
                            symbol: "paperplane"
                        ) { app.route = .httpClient }
                    } else {
                        labButton(
                            title: app.t("Open Pocket Network", "Abrir a Rede de bolso"),
                            symbol: "point.3.connected.trianglepath.dotted"
                        ) { app.route = .network }
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollEdgeEffectStyle(.soft, for: .top)
    }

    private func relatedCheckpoints(isHTTP: Bool) -> [Checkpoint] {
        let direct = app.allCheckpoints.filter { $0.chapter == reading.id }
        if !direct.isEmpty { return direct }
        let partBook = app.book(for: isHTTP ? .http : .tcp)
        return Array(partBook.checkpoints.prefix(3))
    }

    private func cleanHeading(_ markdown: String) -> String {
        markdown.replacingOccurrences(of: "`", with: "")
    }

    private func tocRow(_ heading: String, number: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(number)")
                    .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35, weight: .semibold, design: .monospaced).monospacedDigit())
                    .foregroundStyle(Theme.secondary)
                    .frame(minWidth: 16, alignment: .trailing)
                Text(cleanHeading(heading))
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4))
                    .foregroundStyle(Theme.prose)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 4)
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func checkpointRow(_ checkpoint: Checkpoint) -> some View {
        let saved = app.progress.progress(checkpoint.id)
        return Button { app.route = .checkpoint(checkpoint.id) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if saved.solved {
                    Image(systemName: "checkmark.circle.fill")
                        .font(Theme.scaled(12, scale: scale, maxFactor: 1.35))
                        .foregroundStyle(Theme.pass)
                } else {
                    Text("\(checkpoint.number)")
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35, weight: .semibold, design: .monospaced).monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                        .frame(minWidth: 16, alignment: .trailing)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(checkpoint.title)
                        .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .semibold))
                        .foregroundStyle(Theme.text)
                    Text(checkpoint.concept)
                        .font(Theme.scaled(11.5, scale: scale, maxFactor: 1.35))
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 4)
                if !saved.solved, saved.total > 0 {
                    Text("\(saved.passed)/\(saved.total)")
                        .font(Theme.scaled(11, scale: scale, maxFactor: 1.3).monospacedDigit())
                        .foregroundStyle(Theme.secondary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func labButton(title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .foregroundStyle(Theme.link)
                    .accessibilityHidden(true)
                Text(title)
                    .font(Theme.scaled(13, scale: scale, maxFactor: 1.4, weight: .medium))
                    .foregroundStyle(Theme.text)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(radius: Theme.innerRadius)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
