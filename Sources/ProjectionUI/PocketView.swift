import AppKit
import LearnCore
import LearnUI
import PieceCore
import PieceUI
import ProjectionCore
import SwiftUI
import UniformTypeIdentifiers

/// What decides a frame: if nothing here changes, the drawing is the same.
private struct Request: Equatable {
    var scene: LabScene
    var files: [MinePiece]
    var language: AppLanguage
    var dark: Bool
}

/// What the drag is moving, decided when it starts.
private enum Grab {
    case pointA, pointB
    case orbit(azimuth: Double, elevation: Double)
    case pan(Double)
    case turn(Double)
    case depth(Double)
    case globe(longitude: Double, latitude: Double)
    case nothing
}

/// The pocket projector: the drawing, the stage controls and, in the guided path, the bet card.
struct PocketView: View {
    @Environment(CourseModel.self) private var app
    @Environment(PocketLab.self) private var lab
    @Environment(\.textScale) private var scale
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var systemReduce
    let guided: Bool
    @State private var grab: Grab?
    @State private var pinch: Double?
    @State private var showMath = false
    @State private var pending: AsyncStream<Request>.Continuation?

    private var scene: LabScene { lab.scene(guided: guided) }
    private var step: Int { scene.step }
    private var stage: Int { scene.globe.stage }
    private var checkpoint: Checkpoint? { app.allCheckpoints.first { $0.number == step } }
    private func t(_ en: String, _ pt: String) -> String { app.t(en, pt) }
    private func change(_ edit: (inout LabScene) -> Void) { lab.change(guided: guided, edit) }

    private var request: Request {
        Request(scene: scene, files: app.pieces(for: scene), language: app.language, dark: scheme == .dark)
    }

    var body: some View {
        let input = request
        GeometryReader { space in
            let wide = space.size.width >= 940
            VStack(alignment: .leading, spacing: 12) {
                header
                if wide {
                    HStack(alignment: .top, spacing: 18) {
                        surface()
                        side.frame(width: min(380, space.size.width * 0.34))
                    }
                } else {
                    // The drawing uses the full width as long as half the height is left for the
                    // controls. With larger text fewer controls fit per point, and the drawing
                    // gives up the difference. The height is its own only: the legend below grows
                    // with the text, and with the height counted together it ended up under the
                    // controls.
                    surface(height: min(step == 1 ? 380 : space.size.width / 1.6, max(170, space.size.height * 0.52 / max(1, scale) - 44)))
                    side
                }
            }
            .frame(maxWidth: Theme.labMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .padding(18)
        .onChange(of: step) { lab.playing = false }
        .onChange(of: stage) { lab.playing = false }
        .onChange(of: systemReduce, initial: true) { if systemReduce { lab.reduced = true } }
        .onDisappear {
            lab.playing = false
            lab.save(to: app.progress)
        }
        .task(id: lab.playing) { await play() }
        // A slow frame must finish even if the clock has already moved on. While drawing we only
        // keep the most recent request, including when dragging the camera.
        .onChange(of: input) { pending?.yield(input) }
        .task(id: guided) {
            let (frames, sink) = AsyncStream<Request>.makeStream(bufferingPolicy: .bufferingNewest(1))
            pending = sink
            sink.yield(request)
            for await frame in frames {
                guard !Task.isCancelled else { break }
                await render(frame)
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(Theme.label(11, scale: scale)).tracking(Theme.sectionTracking).foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(question).font(Theme.panelTitle(scale)).accessibilityAddTraits(.isHeader).foregroundStyle(Theme.text).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            if guided {
                ControlGroup {
                    Button(stage == 0 ? t("Previous step", "Etapa anterior") : stage == 1 ? back : t("Previous stage", "Estágio anterior"),
                           systemImage: "chevron.left") { lab.move(by: -1) }.disabled(step <= 1)
                    Button(stage == 0 ? t("Next step", "Próxima etapa") : stage == 4 ? back : t("Next stage", "Próximo estágio"),
                           systemImage: "chevron.right") { lab.move(by: 1) }.disabled(step >= 13)
                }
                .labelStyle(.iconOnly).fixedSize()
            }
            Button(t("Math", "Contas"), systemImage: "function") { showMath.toggle() }
                .help(t("The math for the chosen point", "As contas do ponto escolhido"))
                .popover(isPresented: $showMath) { PocketInspector(guided: guided).frame(width: 360, height: 480) }
            Button(t("Export SVG", "Exportar SVG"), systemImage: "square.and.arrow.up", action: export)
                .help(t("Save the current frame as an SVG file", "Salvar o quadro atual num arquivo SVG"))
        }
        .labelStyle(.iconOnly)
    }

    private var back: String { t("Back to the board", "Voltar à placa") }

    private var title: String {
        if stage > 0 { return t("EXTRA · FROM MAP TO GLOBE · STAGE \(stage) OF 4", "EXTRA · DO MAPA AO GLOBO · ESTÁGIO \(stage) DE 4") }
        guard guided else { return t("POCKET PROJECTOR", "PROJETOR DE BOLSO") }
        return t("STEP \(step) OF 13", "ETAPA \(step) DE 13") + (checkpoint.map { " · " + $0.title.uppercased(with: app.language.locale) } ?? "")
    }

    private var question: String {
        switch stage {
        case 1: return t("Can two different places occupy the same pixel?", "Dois lugares diferentes podem ocupar o mesmo pixel?")
        case 2: return t("Which number tells the front from the back?", "Que número separa a frente do lado de trás?")
        case 3: return t("Where does the visible side end?", "Onde termina o lado que se vê?")
        case 4: return t("How does the map close into a globe?", "Como o mapa se fecha em globo?")
        default: break
        }
        if !guided { return "CPU ⇄ RAM" }
        return checkpoint?.concept ?? ""
    }

    // MARK: Drawing

    private func surface(height: CGFloat? = nil) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            let panelView = GeometryReader { proxy in
                let size = proxy.size
                let k = min(size.width / 640, size.height / 400)
                let origin = CGPoint(x: (size.width - 640 * k) / 2, y: (size.height - 400 * k) / 2)
                let drawing = lab.drawing
                let ghost = lab.overlay ? drawing.flatMap { mine in lab.expected?.shapes(missingFrom: mine) } : nil
                Canvas { context, _ in
                    context.translateBy(x: origin.x, y: origin.y)
                    context.scaleBy(x: k, y: k)
                    let box = Path(CGRect(x: 0, y: 0, width: 640, height: 400))
                    context.clip(to: box)
                    guard let drawing else { return }
                    let paper = Self.color(drawing.paper)
                    context.fill(box, with: .color(paper))
                    for mark in drawing.shapes { Self.paint(mark, in: &context, paper: paper) }
                    for mark in ghost ?? [] { Self.paintGhost(mark, in: &context) }
                }
                .background(Theme.fill, in: RoundedRectangle(cornerRadius: Theme.cardRadius))
                .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius))
                .contentShape(Rectangle())
                .onChange(of: size, initial: true) {
                    let panel = LabScene.PanelSize(width: max(1, size.width.rounded()), height: max(1, size.height.rounded()))
                    if panel != scene.panel { change { $0.panel = panel } }
                }
                .onTapGesture { location in
                    tap(CGPoint(x: (location.x - origin.x) / k, y: (location.y - origin.y) / k))
                }
                .simultaneousGesture(DragGesture(minimumDistance: 3).onChanged { value in
                    let start = CGPoint(x: (value.startLocation.x - origin.x) / k, y: (value.startLocation.y - origin.y) / k)
                    drag(from: start, by: CGSize(width: value.translation.width / k, height: value.translation.height / k))
                }.onEnded { _ in grab = nil })
                .simultaneousGesture(MagnifyGesture().onChanged { value in
                    zoom(to: value.magnification)
                }.onEnded { _ in pinch = nil })
                .focusable()
                .onKeyPress(action: key)
                .accessibilityLabel(t("Drawing", "Desenho"))
                .accessibilityHint(surfaceHint)
            }
            if step == 1 {
                // The first experiment needs a panel that changes aspect ratio to reveal the
                // margins around the viewBox.
                panelView.frame(minHeight: height ?? 170, maxHeight: height ?? 400)
            } else {
                panelView.aspectRatio(1.6, contentMode: .fit)
                    .frame(minHeight: height ?? 170, maxHeight: height)
                    .frame(maxWidth: .infinity)
            }
            if let failure = lab.failure {
                Label(failure, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(Theme.fail).font(Theme.scaled(12, scale: scale, maxFactor: 1.4)).fixedSize(horizontal: false, vertical: true)
            }
            Text(surfaceHint).font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.tertiary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var surfaceHint: String {
        if stage == 2 || stage == 3 { return t("Drag to turn the globe. Click a place to follow it.", "Arraste para girar o globo. Clique num lugar para acompanhá-lo.") }
        if stage > 0 { return t("Click a place to follow it in the math.", "Clique num lugar para acompanhá-lo nas contas.") }
        switch step {
        case 1: return t("Click or drag to place P.", "Clique ou arraste para marcar P.")
        case 2, 3: return t("Click to mark A, then B. Drag either one.", "Clique para marcar A e depois B. Arraste qualquer um deles.")
        case 4, 5, 6: return ""
        case 7: return t("Click a vertex to follow it in the math.", "Clique num vértice para acompanhar as contas.")
        case 8: return t("Click a vertex or a face to follow it in the math.", "Clique num vértice ou numa face para acompanhar nas contas.")
        case 9: return t("Drag sideways to turn the view. Click a face to read its brightness.", "Arraste para os lados para girar a vista. Clique numa face para ler o brilho.")
        case 12: return t("Drag sideways to move corner A in depth.", "Arraste para os lados para mover o canto A em profundidade.")
        default:
            return t("Drag to orbit, Shift-drag to slide sideways, pinch to zoom. Keys: arrows, + and −, 1 top, 2 side, 3 isometric, 0 reset.",
                     "Arraste para orbitar, Shift e arraste para deslizar de lado, pinça para o zoom. Teclas: setas, + e −, 1 de cima, 2 de lado, 3 isométrica, 0 restaura.")
        }
    }

    private var hasCamera: Bool { stage == 0 && [10, 11, 13].contains(step) }

    private func tap(_ p: CGPoint) {
        guard (0...640).contains(p.x), (0...400).contains(p.y) else { return }
        if stage == 0, step <= 3 {
            change { scene in
                if scene.step == 1 || scene.plane.a.isEmpty { scene.plane.a = [Double(p.x), Double(p.y)] }
                else if scene.plane.b.isEmpty { scene.plane.b = [Double(p.x), Double(p.y)] }
            }
            return
        }
        guard let pick = hit(p) else { return }
        change { scene in
            switch pick.kind {
            case .site: scene.globe.site = pick.index
            case .vertex:
                scene.pick.part = pick.part
                scene.pick.vertex = pick.index
            case .face:
                let same = scene.pick.part == pick.part && scene.pick.face == pick.index
                scene.pick.part = pick.part
                scene.pick.face = same ? -1 : pick.index
            }
        }
    }

    /// The topmost shape under the click. Vertices are painted after faces, so they win.
    private func hit(_ p: CGPoint) -> Mark.Pick? {
        for mark in (lab.drawing?.shapes ?? []).reversed() {
            guard let pick = mark.pick else { continue }
            let first = CGPoint(x: mark.points[0][0], y: mark.points[0][1])
            switch mark.kind {
            case .dot:
                if hypot(first.x - p.x, first.y - p.y) <= (mark.radius ?? 4) + 7 { return pick }
            case .area:
                var path = Path()
                path.addLines(mark.points.map { CGPoint(x: $0[0], y: $0[1]) })
                path.closeSubpath()
                if path.contains(p) { return pick }
            case .line, .text:
                continue
            }
        }
        return nil
    }

    private func drag(from start: CGPoint, by delta: CGSize) {
        let current = grab ?? begin(at: start)
        grab = current
        let wrap: (Double) -> Double = { angle in
            let turned = (angle + 180).truncatingRemainder(dividingBy: 360)
            return (turned < 0 ? turned + 360 : turned) - 180
        }
        let point = [Double(min(640, max(0, start.x + delta.width))), Double(min(400, max(0, start.y + delta.height)))]
        change { scene in
            switch current {
            case .pointA: scene.plane.a = point
            case .pointB: scene.plane.b = point
            case .orbit(let azimuth, let elevation):
                scene.camera.azimuth = wrap(azimuth - delta.width * 0.4)
                scene.camera.elevation = min(90, max(0, elevation + delta.height * 0.4))
            case .pan(let pan): scene.camera.pan = min(200, max(-200, pan - delta.width / (1.22 * scene.camera.zoom)))
            case .turn(let turn): scene.volume.turn = wrap(turn + delta.width * 0.4)
            case .depth(let depth): scene.clip.depth = min(4, max(-2, depth + delta.width / 40))
            case .globe(let longitude, let latitude):
                scene.globe.longitude = wrap(longitude - delta.width * 0.45)
                scene.globe.latitude = min(90, max(-90, latitude + delta.height * 0.45))
            case .nothing: break
            }
        }
    }

    private func begin(at start: CGPoint) -> Grab {
        let scene = scene
        if stage == 2 || stage == 3 { return .globe(longitude: scene.globe.longitude, latitude: scene.globe.latitude) }
        if stage > 0 { return .nothing }
        switch step {
        case 1: return .pointA
        case 2, 3:
            func distance(_ p: [Double]) -> Double { p.count == 2 ? hypot(p[0] - start.x, p[1] - start.y) : .infinity }
            let (a, b) = (distance(scene.plane.a), distance(scene.plane.b))
            return min(a, b) > 30 ? .nothing : a <= b ? .pointA : .pointB
        case 9: return .turn(scene.volume.turn)
        case 12: return .depth(scene.clip.depth)
        case 10, 11, 13:
            return NSEvent.modifierFlags.contains(.shift)
                ? .pan(scene.camera.pan) : .orbit(azimuth: scene.camera.azimuth, elevation: scene.camera.elevation)
        default: return .nothing
        }
    }

    /// The pinch changes the zoom in orthographic and the distance in perspective: zooming in is
    /// getting closer.
    private func zoom(to magnification: Double) {
        guard hasCamera || stage == 2 || stage == 3 else { return }
        let scene = scene
        let start = pinch ?? (stage > 0 ? scene.globe.zoom : scene.camera.perspective ? scene.camera.distance : scene.camera.zoom)
        pinch = start
        change { scene in
            if scene.globe.stage > 0 { scene.globe.zoom = min(2.5, max(0.5, start * magnification)) }
            else if scene.camera.perspective { scene.camera.distance = min(900, max(scene.step == 11 ? 200 : 40, start / magnification)) }
            else { scene.camera.zoom = min(4, max(0.4, start * magnification)) }
        }
    }

    private func key(_ press: KeyPress) -> KeyPress.Result {
        if press.key == .space, lab.hasClock(scene), !lab.reduced {
            lab.playing.toggle()
            return .handled
        }
        guard hasCamera else { return .ignored }
        let slide = press.modifiers.contains(.shift)
        var handled = true
        change { scene in
            switch press.key {
            case .leftArrow: if slide { scene.camera.pan -= 10 } else { scene.camera.azimuth -= 5 }
            case .rightArrow: if slide { scene.camera.pan += 10 } else { scene.camera.azimuth += 5 }
            case .upArrow: scene.camera.elevation = min(90, scene.camera.elevation + 5)
            case .downArrow: scene.camera.elevation = max(0, scene.camera.elevation - 5)
            case "+", "=": scene.camera.closer(1.1)
            case "-": scene.camera.closer(1 / 1.1)
            case "1": scene.camera.look(.top)
            case "2": scene.camera.look(.side)
            case "3": scene.camera.look(.isometric)
            case "0": scene.camera.reset()
            default: handled = false
            }
            if scene.step == 11 { scene.camera.distance = max(200, scene.camera.distance) }
            scene.camera.pan = min(200, max(-200, scene.camera.pan))
            if scene.camera.azimuth > 180 { scene.camera.azimuth -= 360 }
            if scene.camera.azimuth < -180 { scene.camera.azimuth += 360 }
        }
        return handled ? .handled : .ignored
    }

    // MARK: Painting

    static func color(_ value: UInt32) -> Color {
        Color(red: Double(value >> 16) / 255, green: Double((value >> 8) & 255) / 255, blue: Double(value & 255) / 255)
    }

    private static func path(_ mark: Mark) -> Path {
        var path = Path()
        path.addLines(mark.points.map { CGPoint(x: $0[0], y: $0[1]) })
        if mark.kind == .area { path.closeSubpath() }
        return path
    }

    private static func paint(_ mark: Mark, in context: inout GraphicsContext, paper: Color) {
        let first = CGPoint(x: mark.points[0][0], y: mark.points[0][1])
        let style = StrokeStyle(lineWidth: mark.width ?? 1, lineCap: .round, lineJoin: .round, dash: mark.dashed == true ? [5, 4] : [])
        switch mark.kind {
        case .line, .area:
            let path = path(mark)
            if let fill = mark.fill { context.fill(path, with: .color(color(fill))) }
            if let stroke = mark.stroke { context.stroke(path, with: .color(color(stroke)), style: style) }
        case .dot:
            let radius = mark.radius ?? 3
            let circle = Path(ellipseIn: CGRect(x: first.x - radius, y: first.y - radius, width: radius * 2, height: radius * 2))
            if let fill = mark.fill { context.fill(circle, with: .color(color(fill))) }
            if let stroke = mark.stroke { context.stroke(circle, with: .color(color(stroke)), style: style) }
        case .text:
            let anchor: UnitPoint = [.leading, .center, .trailing][mark.anchor ?? 0]
            let font = Font.system(size: 13, weight: .medium)
            // The outline in the paper color keeps the letter readable over the drawing, at any rotation.
            let halo = context.resolve(Text(verbatim: mark.text ?? "").font(font).foregroundStyle(paper))
            for (dx, dy) in [(-1.3, 0.0), (1.3, 0.0), (0.0, -1.3), (0.0, 1.3), (-0.9, -0.9), (0.9, -0.9), (-0.9, 0.9), (0.9, 0.9)] {
                context.draw(halo, at: CGPoint(x: first.x + dx, y: first.y + dy), anchor: anchor)
            }
            context.draw(Text(verbatim: mark.text ?? "").font(font).foregroundStyle(color(mark.fill ?? 0)), at: first, anchor: anchor)
        }
    }

    /// What the reference draws and the learner doesn't: only the outlines, dashed.
    private static func paintGhost(_ mark: Mark, in context: inout GraphicsContext) {
        let ink = GraphicsContext.Shading.color(color(0xe8830c).opacity(0.85))
        let style = StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round, dash: [4, 3])
        switch mark.kind {
        case .line, .area:
            context.stroke(path(mark), with: ink, style: style)
        case .dot:
            let radius = (mark.radius ?? 3) + 3
            let p = mark.points[0]
            context.stroke(Path(ellipseIn: CGRect(x: p[0] - radius, y: p[1] - radius, width: radius * 2, height: radius * 2)), with: ink, style: style)
        case .text:
            break
        }
    }

    // MARK: Frames

    private func render(_ input: Request) async {
        do {
            let frame = try await app.engine.frame(input.scene, mine: input.files, language: input.language, dark: input.dark)
            let expected = input.files.isEmpty
                ? nil : try? await app.reference.frame(input.scene, mine: [], language: input.language, dark: input.dark)
            guard !Task.isCancelled else { return }
            lab.drawing = frame
            lab.expected = expected
            lab.failure = nil
        } catch {
            guard !Task.isCancelled else { return }
            lab.failure = (error as? CompileError)?.message ?? String(describing: error)
            lab.drawing = nil
            lab.expected = nil
            lab.playing = false
        }
    }

    /// The simulation clock advances by the time that actually passed, not per frame drawn: the
    /// speed is the same on a 60 Hz screen and on a 120 Hz one.
    private func play() async {
        guard lab.playing else { return }
        lab.rewindIfDone(guided: guided)
        var last = ContinuousClock.now
        while lab.playing && !Task.isCancelled {
            do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
            let now = ContinuousClock.now
            lab.advance((now - last) / .seconds(1) * lab.speed, guided: guided)
            last = now
        }
    }

    /// The SVG always comes out in the light palette, with the pieces that are in use.
    private func export() {
        var input = request
        input.dark = false
        Task {
            guard let drawing = try? await app.engine.frame(input.scene, mine: input.files, language: input.language, dark: false) else { return }
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.svg]
            panel.nameFieldStringValue = "projection.svg"
            guard panel.runModal() == .OK, let url = panel.url else { return }
            do { try drawing.svg.write(to: url, atomically: true, encoding: .utf8) }
            catch { lab.failure = error.localizedDescription }
        }
    }

    // MARK: Beside the drawing

    private var side: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if guided { GuidePanel() }
                Controls(guided: guided)
            }
            .padding(.trailing, 14)
        }
        .id("\(guided)-\(step)-\(stage)")
    }
}

extension PocketLab {
    /// The scenes that have a clock: the moving point, the board and the transition from the map to
    /// the globe.
    func hasClock(_ scene: LabScene) -> Bool {
        scene.globe.stage == 4 || (scene.globe.stage == 0 && (scene.step == 3 || scene.step == 13))
    }
}

extension LabScene.Camera {
    enum Preset { case top, side, isometric }

    mutating func look(_ preset: Preset) {
        switch preset {
        case .top: (azimuth, elevation) = (0, 90)
        case .side: (azimuth, elevation) = (0, 0)
        case .isometric: (azimuth, elevation) = (LabScene.isoAzimuth, LabScene.isoElevation)
        }
    }

    /// Some view, outside the isometric one: that of the camera stage before the bet.
    mutating func tilt() { (azimuth, elevation) = (20, 20) }
    var isTilted: Bool { azimuth == 20 && elevation == 20 }

    /// Zooming in is magnifying in orthographic and shortening the distance in perspective.
    mutating func closer(_ factor: Double) {
        if perspective { distance = min(900, max(40, distance / factor)) }
        else { zoom = min(4, max(0.4, zoom * factor)) }
    }
}
