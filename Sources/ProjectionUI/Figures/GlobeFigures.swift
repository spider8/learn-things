import LearnCore
import LearnUI
import PieceUI
import SwiftUI

/// O globo e a rota do sinal: as duas leituras do fim do curso.
enum GlobeFigures: String, FigureGroup {
    case mapPlace = "map-place"
    case spherePlace = "sphere-place"
    case twoPlaces = "two-places"
    case routeDistance = "route-distance"

    var body: some View {
        switch self {
        case .mapPlace: MapPlaceFigure()
        case .spherePlace: SpherePlaceFigure()
        case .twoPlaces: TwoPlacesFigure()
        case .routeDistance: RouteFigure()
        }
    }
}

private enum PlaceInk {
    static let longitude = TokenPalette.number
    static let latitude = TokenPalette.op
    static let a = AxisPalette.x
    static let b = AxisPalette.z
}

/// Um lugar pronto para visitar, em graus.
private struct Place: Hashable {
    let longitude: Double
    let latitude: Double
    static let a = Place(longitude: 30, latitude: 0), b = Place(longitude: 150, latitude: 0)
}

private struct PlaceControls: View {
    @Environment(\.appLanguage) private var lang
    @Binding var place: Place
    let third: (Place, String)

    var body: some View {
        FigurePicker(label: lang.t("Place", "Lugar"), selection: $place, options: [(.a, "A"), (.b, "B"), third])
        VStack(spacing: 6) {
            FigureSlider(label: "λ longitude", value: Binding(get: { place.longitude }, set: { place = Place(longitude: $0, latitude: place.latitude) }),
                         range: -180...180, step: 5, text: lang.number(place.longitude) + "°")
            FigureSlider(label: "φ latitude", value: Binding(get: { place.latitude }, set: { place = Place(longitude: place.longitude, latitude: $0) }),
                         range: -90...90, step: 5, text: lang.number(place.latitude) + "°")
        }
    }
}

private struct MapPlaceFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var place = Place.a

    var body: some View {
        let u = 50 * FigureMath.radians(place.longitude), v = 50 * FigureMath.radians(place.latitude)
        VStack(spacing: 14) {
            FigureScene(400, 206, label: lang.t(
                "A map with the place \(lang.number(u, 1)) to the right of the center and \(lang.number(v, 1)) up.",
                "Um mapa com o lugar \(lang.number(u, 1)) à direita do centro e \(lang.number(v, 1)) acima.")) { draw($0, u, v) }
            PlaceControls(place: $place, third: (Place(longitude: -60, latitude: 45), lang.t("45° N, 60° W", "45° N, 60° O")))
            LiveCode(code(place), reserving: [code(Place(longitude: -145, latitude: -85))])
        }
    }

    private func code(_ place: Place) -> [String] {
        let scale = lang.t("scale", "escala")
        func line(_ name: String, _ origin: String, _ sign: String, _ symbol: String, _ degrees: Double) -> String {
            let angle = FigureMath.radians(degrees), moved = 50 * angle * (sign == "+" ? 1 : -1)
            return "\(name) = \(origin) \(sign) \(scale) * \(symbol) // \(origin) \(sign) 50 * \(codeNumber(angle, 3)) = \(origin) \(moved < 0 || (moved == 0 && sign == "-") ? "-" : "+") \(codeNumber(abs(moved), 1))"
        }
        return [line("u", "cx", "+", "λ", place.longitude), line("v", "cy", "-", "φ", place.latitude)]
    }

    private func draw(_ pen: FigurePen, _ u: Double, _ v: Double) {
        let center = CGPoint(x: 200, y: 98), w = 50 * Double.pi, h = w / 2
        pen.fill([CGPoint(x: 200 - w, y: 98 - h), CGPoint(x: 200 + w, y: 98 - h), CGPoint(x: 200 + w, y: 98 + h), CGPoint(x: 200 - w, y: 98 + h)], Theme.link.opacity(0.08))
        for i in -6...6 { let x = 200 + Double(i) * w / 6; pen.line([CGPoint(x: x, y: 98 - h), CGPoint(x: x, y: 98 + h)], Theme.link.opacity(i == 0 ? 0.7 : 0.25), width: 1) }
        for i in -3...3 { let y = 98 + Double(i) * h / 3; pen.line([CGPoint(x: 200 - w, y: y), CGPoint(x: 200 + w, y: y)], Theme.link.opacity(i == 0 ? 0.7 : 0.25), width: 1) }
        pen.text("Greenwich", CGPoint(x: 200, y: 98 + h + 5), anchor: .top)
        pen.text(lang.t("equator", "equador"), CGPoint(x: 200 - w + 3, y: 95), anchor: .bottomLeading)
        let corner = CGPoint(x: 200 + u, y: 98), spot = CGPoint(x: corner.x, y: 98 - v)
        pen.line([center, corner], PlaceInk.longitude, width: 4)
        pen.line([corner, spot], PlaceInk.latitude, width: 4)
        pen.dot(center, Theme.secondary, radius: 3.5)
        pen.dot(spot, Theme.text, radius: 6)
        if abs(u) > 22 { pen.text(lang.number(u, 1), CGPoint(x: (center.x + corner.x) / 2, y: 98 + (v < 0 ? -4 : 5)), PlaceInk.longitude, anchor: v < 0 ? .bottom : .top, strong: true) }
        if abs(v) > 14 { pen.text(lang.number(v, 1), CGPoint(x: corner.x + (u < 0 ? -7 : 7), y: 98 - v / 2), PlaceInk.latitude, anchor: u < 0 ? .trailing : .leading, strong: true) }
    }
}

/// De lado, a latitude dá a altura e o raio do paralelo; de cima, a longitude gira nesse raio.
private struct SpherePlaceFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var place = Place.a

    private var point: [Double] { FigureMath.sphere(FigureMath.radians(place.longitude), FigureMath.radians(place.latitude)) }

    var body: some View {
        VStack(spacing: 14) {
            FigureScene(424, 214, label: lang.t(
                "Seen from the side, height \(lang.number(point[2], 2)) and radius \(lang.number(cos(FigureMath.radians(place.latitude)), 2)); from above, the longitude turns \(Int(place.longitude)) degrees.",
                "De lado, altura \(lang.number(point[2], 2)) e raio \(lang.number(cos(FigureMath.radians(place.latitude)), 2)); de cima, a longitude gira \(Int(place.longitude)) graus."), draw: draw)
            PlaceControls(place: $place, third: (Place(longitude: 70, latitude: 90), lang.t("pole", "polo")))
            LiveCode(["sphere(radians(\(codeNumber(place.longitude))), radians(\(codeNumber(place.latitude)))); // \(codeList(point, 3))"],
                     reserving: [["sphere(radians(-145), radians(-45)); // [-0.866, -0.866, -0.866]"]])
        }
    }

    private func draw(_ pen: FigurePen) {
        let radius = 80.0, side = CGPoint(x: 100, y: 116), above = CGPoint(x: 322, y: 116)
        let latitude = FigureMath.radians(place.latitude), ring = cos(latitude) * radius
        pen.text(lang.t("from the side", "de lado"), CGPoint(x: side.x, y: 8))
        pen.circle(side, radius: radius, Theme.tertiary, fill: Theme.link.opacity(0.07))
        pen.line([CGPoint(x: side.x - radius, y: side.y), CGPoint(x: side.x + radius, y: side.y)], Theme.tertiary, width: 1, dash: [4, 4])
        let foot = CGPoint(x: side.x, y: side.y - sin(latitude) * radius), spot = CGPoint(x: side.x + ring, y: foot.y)
        pen.line([CGPoint(x: side.x - ring, y: foot.y), foot], PlaceInk.longitude.opacity(0.4), width: 1.5)
        pen.line([side, foot], PlaceInk.latitude, width: 4)
        pen.line([foot, spot], PlaceInk.longitude, width: 4)
        pen.line([side, spot], Theme.text)
        if abs(place.latitude) >= 15 { pen.text(lang.t("sin φ", "sen φ"), CGPoint(x: side.x - 7, y: (side.y + foot.y) / 2), PlaceInk.latitude, anchor: .trailing, strong: true) }
        if ring > 30 { pen.text("cos φ", CGPoint(x: side.x + ring / 2, y: foot.y + (place.latitude < 0 ? 5 : -5)), PlaceInk.longitude, anchor: place.latitude < 0 ? .top : .bottom, strong: true) }
        pen.dot(spot, Theme.text, radius: 6)

        pen.text(lang.t("from above", "de cima"), CGPoint(x: above.x, y: 8))
        pen.circle(above, radius: radius, Theme.tertiary, fill: Theme.link.opacity(0.07))
        if ring > 1, ring < radius - 1 { pen.circle(above, radius: ring, PlaceInk.longitude.opacity(0.6), dash: [3, 3]) }
        pen.line([above, CGPoint(x: above.x + radius, y: above.y)], Theme.tertiary, width: 1)
        pen.text("Greenwich", CGPoint(x: above.x + radius - 2, y: above.y + (place.longitude <= 0 ? -4 : 4)), anchor: place.longitude <= 0 ? .bottomTrailing : .topTrailing)
        pen.arc(above, radius: 22, from: 0, to: -place.longitude, Theme.text)
        let turned = CGPoint(x: above.x + point[0] * radius, y: above.y - point[1] * radius)
        pen.line([above, turned], PlaceInk.longitude, width: 4)
        pen.dot(turned, Theme.text, radius: 6)
        pen.text("λ", CGPoint(x: above.x + 33 * cos(FigureMath.radians(place.longitude / 2)), y: above.y - 33 * sin(FigureMath.radians(place.longitude / 2))), Theme.text, strong: true)
    }
}

/// A e B no equador: o mesmo pixel, e o terceiro número que os separa.
private struct TwoPlacesFigure: View {
    @Environment(\.appLanguage) private var lang
    @State private var center = 0.0
    private let places: [(name: String, longitude: Double, tint: Color)] = [("A", 30, PlaceInk.a), ("B", 150, PlaceInk.b)]

    var body: some View {
        let seen = places.map { FigureMath.equator($0.longitude, center: center) }
        VStack(spacing: 14) {
            LiveCode([lang.t("cosc = sin(φ₀) * sin(φ) + cos(φ₀) * cos(φ) * cos(λ - λ₀)", "cosc = sen(φ₀) * sen(φ) + cos(φ₀) * cos(φ) * cos(λ - λ₀)")])
            FigureScene(424, 232, label: lang.t(
                "Seen from longitude \(Int(center)): A has cosc \(lang.number(seen[0].cosc, 3)) and B has cosc \(lang.number(seen[1].cosc, 3)).",
                "Visto da longitude \(Int(center)): A tem cosc \(lang.number(seen[0].cosc, 3)) e B tem cosc \(lang.number(seen[1].cosc, 3)).")) { draw($0, seen) }
            FigureSlider(label: lang.t("view λ₀", "vista λ₀"), value: $center, range: -180...180, step: 5, text: lang.number(center) + "°")
            FigureTable(
                header: [lang.t("Place", "Lugar"), "λ − λ₀", lang.t("On the screen", "Na tela"), "cosc", lang.t("Side", "Lado")],
                rows: places.indices.map { i in
                    let side = seen[i].right * 100
                    return [places[i].name, "\(lang.number(places[i].longitude - center))°", "cx \(side < -1e-9 ? "−" : "+") \(lang.number(abs(side), 1))",
                            lang.number(seen[i].cosc, 3),
                            seen[i].cosc >= 0 ? lang.t("front", "frente") : lang.t("back", "trás")]
                }, mono: [1, 2, 3])
        }
    }

    private func draw(_ pen: FigurePen, _ seen: [(right: Double, cosc: Double)]) {
        let radius = 72.0, above = CGPoint(x: 104, y: 112), front = CGPoint(x: 320, y: 112)
        pen.text(lang.t("from above the pole", "de cima do polo"), CGPoint(x: above.x, y: 8))
        pen.circle(above, radius: radius, Theme.tertiary)
        // Quem olha fica embaixo: a metade de baixo é a da frente, e a direita dele é a do papel.
        pen.fill((0...36).map { i in
            let step = FigureMath.direction(Double(i) * 5)
            return CGPoint(x: above.x + step[0] * radius, y: above.y + step[1] * radius)
        }, Theme.link.opacity(0.16))
        pen.line([CGPoint(x: above.x - radius, y: above.y), CGPoint(x: above.x + radius, y: above.y)], Theme.tertiary, width: 1, dash: [4, 4])
        // O olho fica além dos nomes A e B, que dão a volta no globo a 15 da borda.
        pen.arrow(CGPoint(x: above.x, y: above.y + radius + 45), CGPoint(x: above.x, y: above.y + radius + 26), Theme.link)
        pen.text(lang.t("eye", "olho"), CGPoint(x: above.x + 8, y: above.y + radius + 38), Theme.link, anchor: .leading, strong: true)
        pen.text(lang.t("on the screen", "na tela"), CGPoint(x: front.x, y: 8))
        pen.circle(front, radius: radius, Theme.tertiary, fill: Theme.link.opacity(0.16))
        pen.line([CGPoint(x: front.x - radius, y: front.y), CGPoint(x: front.x + radius, y: front.y)], Theme.tertiary, width: 1)
        // O de trás primeiro e maior: no mesmo pixel, os dois ainda se veem.
        for i in places.indices.sorted(by: { seen[$0].cosc < seen[$1].cosc }) {
            let place = places[i], hidden = seen[i].cosc < 0
            let real = CGPoint(x: above.x + seen[i].right * radius, y: above.y + seen[i].cosc * radius)
            pen.line([above, real], place.tint.opacity(0.6), width: 1.5)
            pen.dot(real, place.tint, radius: 6)
            pen.text(place.name, CGPoint(x: above.x + seen[i].right * (radius + 15), y: above.y + seen[i].cosc * (radius + 15)), place.tint, strong: true)
            let spot = CGPoint(x: front.x + seen[i].right * radius, y: front.y)
            pen.dot(spot, place.tint, radius: hidden ? 10 : 5.5, hollow: hidden)
            pen.text(place.name, CGPoint(x: spot.x, y: spot.y + (i == 0 ? -20 : 20)), place.tint, strong: true)
        }
    }
}

struct RouteFigure: View {
    @Environment(\.appLanguage) private var lang
    @Environment(\.figureAccent) private var accent
    @State private var distance = 50.0
    nonisolated static let route: [[Double]] = [[0, 0, 0], [30, 0, 0], [30, 40, 0]]

    var body: some View {
        let point = FigureMath.pointAt(Self.route, distance)
        VStack(spacing: 14) {
            FigureScene(300, 230, label: lang.t("The signal at \(codeList(point)) after \(lang.number(distance)) units.", "O sinal em \(codeList(point)) depois de \(lang.number(distance)) unidades.")) { draw($0, point) }
            FigureSlider(label: lang.t("Distance", "Distância"), value: $distance, range: -10...80, step: 1, text: lang.number(distance))
            LiveCode(["const route = [[0, 0, 0], [30, 0, 0], [30, 40, 0]];", "pathLength(route); // 70", "pointAt(route, \(codeNumber(distance))); // \(codeList(point))"])
            FigureNote(note(distance), reserving: [-1, 15, 30, 50, 71].map(note), lines: .center)
        }
    }

    private func note(_ distance: Double) -> String {
        switch distance {
        case ..<0: lang.t("Before the start: it stays at the first point.", "Antes do começo: fica no primeiro ponto.")
        case ..<30: lang.t("On the first stretch, \(lang.number(distance)) of its 30.", "No primeiro trecho, \(lang.number(distance)) dos 30.")
        case 30: lang.t("Exactly at the corner.", "Exatamente na esquina.")
        case ...70: lang.t("30 spent on the first stretch, \(lang.number(distance - 30)) of the 40 on the second.", "30 gastos no primeiro trecho, \(lang.number(distance - 30)) dos 40 no segundo.")
        default: lang.t("Past the total of 70: it stays at the last point.", "Além do total de 70: fica no último ponto.")
        }
    }

    private func draw(_ pen: FigurePen, _ point: [Double]) {
        func at(_ p: [Double]) -> CGPoint { CGPoint(x: 84 + p[0] * 4.4, y: 30 + p[1] * 4.4) }
        let stops = Self.route.map(at), spot = at(point)
        pen.line(stops, Theme.progressTrack, width: 8)
        pen.line(distance > 30 ? [stops[0], stops[1], spot] : [stops[0], spot], accent, width: 8)
        for stop in stops { pen.dot(stop, Theme.text, radius: 4) }
        pen.text("(0, 0, 0)", CGPoint(x: stops[0].x, y: stops[0].y + 14), anchor: .top)
        pen.text("(30, 0, 0)", CGPoint(x: stops[1].x, y: stops[1].y - 14), anchor: .bottom)
        pen.text("(30, 40, 0)", CGPoint(x: stops[2].x - 14, y: stops[2].y), anchor: .trailing)
        pen.text("30", CGPoint(x: (stops[0].x + stops[1].x) / 2, y: stops[0].y - 9), Theme.text, anchor: .bottom, strong: true)
        pen.text("40", CGPoint(x: stops[1].x + 12, y: (stops[1].y + stops[2].y) / 2), Theme.text, anchor: .leading, strong: true)
        pen.dot(spot, accent, radius: 10)
        pen.dot(spot, Theme.panel, radius: 4)
    }
}
