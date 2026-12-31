import LearnUI
import PieceCore
import PieceUI
import ProjectionCore
import SwiftUI

/// A scene's controls: only those of the stage the learner is on, plus those of earlier ones that
/// still apply. In the free lab the stage is the board's, and everything shows.
struct Controls: View {
    @Environment(CourseModel.self) private var app
    @Environment(PocketLab.self) private var lab
    @Environment(\.textScale) private var scale
    let guided: Bool
    /// The width of each visible control's name: they all take the column of the widest.
    @State private var titleWidths: [AnyKeyPath: CGFloat] = [:]

    private var scene: LabScene { lab.scene(guided: guided) }
    private var step: Int { scene.step }
    private var stage: Int { scene.globe.stage }
    private func t(_ en: String, _ pt: String) -> String { app.t(en, pt) }

    private func bind<Value>(_ path: WritableKeyPath<LabScene, Value>) -> Binding<Value> {
        Binding(get: { lab.scene(guided: guided)[keyPath: path] },
                set: { value in lab.change(guided: guided) { $0[keyPath: path] = value } })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if stage > 0 {
                globe
            } else {
                stepControls
                if lab.hasClock(scene), step != 3 || scene.plane.b.count == 2 { playback }
                if step >= 7, step != 12 { layers }
            }
            if !app.pieces(for: scene).isEmpty {
                Toggle(t("Outline where the reference differs", "Contornar onde a referência difere"), isOn: Bindable(lab).overlay)
            }
        }
        .font(Theme.scaled(11, scale: scale, maxFactor: 1.4))
        .figureControls()
    }

    private func slider(_ title: String, _ path: WritableKeyPath<LabScene, Double>, _ range: ClosedRange<Double>,
                        step: Double? = nil, unit: String = "") -> some View {
        let value = bind(path)
        // The Slider's `step:` draws a tick per step, and with 360 steps they turn into a second
        // track. The value is rounded here.
        let snapped = Binding(get: { value.wrappedValue }, set: { next in
            value.wrappedValue = step.map { (next / $0).rounded() * $0 } ?? next
        })
        let text = app.language.number(value.wrappedValue, 2) + unit
        return LabeledContent {
            HStack(spacing: 8) {
                Slider(value: snapped, in: range)
                    .accessibilityLabel(title)
                    .accessibilityValue(text)
                Text(text)
                    .monospacedDigit().foregroundStyle(Theme.secondary).frame(width: 58 * min(max(scale, 1), 1.4), alignment: .trailing)
            }
        } label: {
            Text(title).fixedSize()
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { titleWidths[path] = $0 }
                .onDisappear { titleWidths[path] = nil }
                .frame(width: max(86, titleWidths.values.max() ?? 0), alignment: .leading)
                .accessibilityHidden(true)
        }
    }

    // MARK: The stage

    @ViewBuilder private var stepControls: some View {
        switch step {
        case 1:
            Toggle(t("Grid", "Grade"), isOn: bind(\.layers.grid))
            if !scene.plane.a.isEmpty { Button(t("Clear the drawing", "Limpar o desenho")) { clearPlane() } }
        case 2:
            Toggle(t("Grid", "Grade"), isOn: bind(\.layers.grid))
            if scene.plane.b.count == 2 {
                Picker(t("Path from A to B", "Caminho de A até B"), selection: bind(\.plane.legs)) {
                    Text(t("Sideways", "Para o lado")).tag(1)
                    Text(t("Vertical", "Vertical")).tag(2)
                    Text(t("Segment", "Segmento")).tag(3)
                }
                .pickerStyle(.segmented).labelsHidden()
            }
            if !scene.plane.a.isEmpty { Button(t("Mark A and B again", "Marcar A e B de novo")) { clearPlane() } }
        case 3:
            if scene.plane.b.count != 2 {
                Text(t("Mark A and B first.", "Marque A e B primeiro.")).foregroundStyle(Theme.secondary)
            }
        case 4:
            slider(t("Floor axes", "Eixos do chão"), \.tilt.angle, 0...60, step: 1, unit: "°")
        case 5:
            slider("x", \.tilt.x, -60...60, step: 1)
            slider("y", \.tilt.y, -60...60, step: 1)
            slider("z", \.tilt.z, 0...60, step: 1)
            HStack {
                Toggle(t("X arrow", "Seta X"), isOn: bind(\.tilt.showX))
                Toggle(t("Y arrow", "Seta Y"), isOn: bind(\.tilt.showY))
                Toggle(t("Z arrow", "Seta Z"), isOn: bind(\.tilt.showZ))
            }
            Divider()
            slider(t("Center", "Centro"), \.tilt.center, -40...40, step: 1)
            slider(t("Scale", "Escala"), \.tilt.scale, 0.5...4)
            slider(t("Offset", "Deslocamento"), \.tilt.shift, -200...200, step: 1)
            slider(t("Plan → isometric", "Planta → isométrica"), \.tilt.blend, 0...1)
            Toggle(t("Grid", "Grade"), isOn: bind(\.layers.grid))
        case 6:
            Stepper(value: bind(\.tilt.corners), in: 0...5) {
                Text(scene.tilt.corners == 5 ? t("Outline closed", "Contorno fechado")
                     : t("Corners projected: \(scene.tilt.corners)", "Cantos projetados: \(scene.tilt.corners)"))
            }
            Toggle(t("Swap indices 1 and 2", "Trocar os índices 1 e 2"), isOn: bind(\.tilt.swap))
        case 7:
            slider(t("Height", "Altura"), \.volume.height, 0...100, step: 1)
        case 8:
            Toggle(t("Hide faces turned away", "Esconder as faces de costas"), isOn: bind(\.volume.cull))
            Toggle(t("Paint the faces", "Pintar as faces"), isOn: bind(\.volume.filled))
            Toggle(t("Reverse the corner order of the top face", "Inverter a ordem dos cantos do tampo"), isOn: bind(\.volume.reverse))
            Divider()
            Toggle(t("Two pieces: a bar and a cube", "Duas peças: uma barra e um cubo"), isOn: bind(\.volume.pair))
            if scene.volume.pair { Toggle(t("Split the bar in four", "Dividir a barra em quatro"), isOn: bind(\.volume.split)) }
        case 9:
            painting
            slider(t("Turn the view", "Girar a vista"), \.volume.turn, -180...180, step: 1, unit: "°")
        case 12:
            slider(t("Depth of A", "Profundidade de A"), \.clip.depth, -2...4)
            Toggle(t("Clip before dividing", "Recortar antes de dividir"), isOn: bind(\.clip.enabled))
        case 10, 11, 13:
            camera
        default:
            EmptyView()
        }
    }

    private func clearPlane() {
        lab.playing = false
        lab.change(guided: guided) {
            $0.plane.a = []
            $0.plane.b = []
            $0.plane.t = 0
        }
    }

    @ViewBuilder private var painting: some View {
        Picker(t("Painting", "Pintura"), selection: bind(\.volume.style)) {
            Text(t("Wireframe", "Arame")).tag(0)
            Text(t("One color", "Uma cor")).tag(1)
            Text(t("Three tones", "Três tons")).tag(2)
            Text(t("Light", "Luz")).tag(3)
        }
        .pickerStyle(.segmented).labelsHidden()
        // In the three tones the light also rotates, so the learner sees that there it changes nothing.
        if scene.volume.style >= 2 { slider(t("Light direction", "Direção da luz"), \.volume.lightAngle, -180...180, step: 1, unit: "°") }
        if scene.volume.style == 3 { slider(t("Ambient light", "Luz ambiente"), \.volume.ambient, 0...1) }
    }

    @ViewBuilder private var camera: some View {
        if step >= 11 {
            Picker(t("Projection", "Projeção"), selection: bind(\.camera.perspective)) {
                Text(t("Orthographic", "Ortográfica")).tag(false)
                Text(t("Perspective", "Perspectiva")).tag(true)
            }
            .pickerStyle(.segmented).labelsHidden()
        }
        slider(t("Orbit", "Órbita"), \.camera.azimuth, -180...180, step: 1, unit: "°")
        slider(t("Elevation", "Elevação"), \.camera.elevation, 0...90, unit: "°")
        if scene.camera.perspective {
            slider(t("Field of view", "Campo de visão"), \.camera.fov, 15...100, step: 1, unit: "°")
            slider(t("Distance", "Distância"), \.camera.distance, (step == 11 ? 200 : 40)...900, step: 1)
        } else {
            slider("Zoom", \.camera.zoom, 0.4...4)
        }
        slider(t("Target x", "Alvo x"), \.camera.target[0], -150...150, step: 1)
        slider(t("Target y", "Alvo y"), \.camera.target[1], -150...150, step: 1)
        slider(t("Sideways offset", "Deslocamento lateral"), \.camera.pan, -200...200, step: 1)
        HStack {
            Button(t("Top", "De cima")) { lab.change(guided: guided) { $0.camera.look(.top) } }
            Button(t("Side", "De lado")) { lab.change(guided: guided) { $0.camera.look(.side) } }
            Button(t("Isometric", "Isométrica")) { lab.change(guided: guided) { $0.camera.look(.isometric) } }
            Button(t("Reset", "Restaurar"), systemImage: "arrow.counterclockwise") { lab.change(guided: guided) { $0.camera.reset() } }
        }
        if step == 13 { painting }
    }

    // MARK: The clock

    private var playback: some View {
        let clock: WritableKeyPath<LabScene, Double> = stage == 4 ? \.globe.t : step == 3 ? \.plane.t : \.time
        let end = step == 13 && stage == 0 ? LabScene.signalPeriod : 1
        let frame = lab.frameStep(for: scene)
        return VStack(alignment: .leading, spacing: 8) {
            slider(step == 13 && stage == 0 ? t("Time", "Tempo") : "t", clock, 0...end, unit: step == 13 && stage == 0 ? " s" : "")
            HStack(spacing: 8) {
                Button(t("Back one frame", "Voltar um quadro"), systemImage: "backward.frame") { nudge(clock, -frame, end) }
                Button(lab.playing ? t("Pause", "Pausar") : t("Play", "Tocar"), systemImage: lab.playing ? "pause.fill" : "play.fill") {
                    lab.playing.toggle()
                }
                .disabled(lab.reduced)
                Button(t("Forward one frame", "Avançar um quadro"), systemImage: "forward.frame") { nudge(clock, frame, end) }
                Picker(t("Speed", "Velocidade"), selection: Bindable(lab).speed) {
                    ForEach([0.25, 0.5, 1, 2], id: \.self) { speed in
                        Text(speed.formatted(.number.locale(app.language.locale)) + "×").tag(speed)
                    }
                }
                .labelsHidden().frame(width: 74 * min(max(scale, 1), 1.4))
            }
            .labelStyle(.iconOnly)
            Toggle(t("Reduce motion: step by hand", "Reduzir movimento: avançar à mão"), isOn: Bindable(lab).reduced)
                .onChange(of: lab.reduced) { if lab.reduced { lab.playing = false } }
        }
    }

    /// One frame forward or back, with the clock stopped.
    private func nudge(_ clock: WritableKeyPath<LabScene, Double>, _ amount: Double, _ end: Double) {
        lab.playing = false
        let scale = lab.reduced ? 15.0 : 1
        lab.change(guided: guided) { $0[keyPath: clock] = min(end, max(0, $0[keyPath: clock] + amount * scale)) }
    }

    // MARK: Layers

    private var layers: some View {
        DisclosureGroup(t("Layers", "Camadas")) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), alignment: .leading)], alignment: .leading, spacing: 6) {
                Toggle(t("Grid", "Grade"), isOn: bind(\.layers.grid))
                Toggle(t("Vertices", "Vértices"), isOn: bind(\.layers.vertices))
                Toggle(t("Labels", "Rótulos"), isOn: bind(\.layers.labels))
                Toggle(t("Axes", "Eixos"), isOn: bind(\.layers.axes))
                if step >= 8 { Toggle(t("Normals", "Normais"), isOn: bind(\.layers.normals)) }
                if step >= 9 {
                    Toggle(t("Faces", "Faces"), isOn: bind(\.layers.faces))
                    Toggle(t("Outlines", "Contornos"), isOn: bind(\.layers.outlines))
                    Toggle(t("Light", "Luz"), isOn: bind(\.layers.light))
                }
            }
            .padding(.top, 4)
        }
    }

    // MARK: The globe

    @ViewBuilder private var globe: some View {
        Picker(t("Place", "Lugar"), selection: bind(\.globe.site)) {
            Text("A · 30° " + t("E", "L")).tag(0)
            Text("B · 150° " + t("E", "L")).tag(1)
            Text("P").tag(2)
        }
        .pickerStyle(.segmented).labelsHidden()
        if scene.globe.site == 2 || stage == 1 {
            slider(t("Longitude of P", "Longitude de P"), \.globe.place[0], -180...180, step: 1, unit: "°")
            slider(t("Latitude of P", "Latitude de P"), \.globe.place[1], -90...90, step: 1, unit: "°")
        }
        if stage >= 2 {
            let frozen = stage == 4
            slider(t("View center λ₀", "Centro da vista λ₀"), \.globe.longitude, -180...180, step: 1, unit: "°").disabled(frozen)
            slider(t("View center φ₀", "Centro da vista φ₀"), \.globe.latitude, -90...90, step: 1, unit: "°").disabled(frozen)
            if frozen {
                Text(t("The camera stays still during the transition.", "A câmera fica parada durante a transição."))
                    .font(Theme.scaled(11, scale: scale, maxFactor: 1.4)).foregroundStyle(Theme.secondary)
            }
            slider("Zoom", \.globe.zoom, 0.5...2.5).disabled(frozen)
        }
        if stage == 3 {
            Toggle(t("Hide the back side", "Esconder o lado de trás"), isOn: bind(\.globe.hide))
            HStack {
                Toggle(t("Parallels", "Paralelos"), isOn: bind(\.globe.parallels))
                Toggle(t("Meridians", "Meridianos"), isOn: bind(\.globe.meridians))
            }
            HStack {
                Toggle(t("Point cloud", "Nuvem de pontos"), isOn: bind(\.globe.cloud))
                Toggle(t("Profile view", "Vista de perfil"), isOn: bind(\.globe.profile))
            }
        }
        if stage == 4 { playback }
    }
}
