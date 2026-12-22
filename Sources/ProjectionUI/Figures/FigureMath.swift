import Foundation

/// As contas que as figuras desenham. São as das peças de referência, e o `FigureMathTests` compara
/// uma com a outra: uma figura não pode ensinar um número que a peça não devolve.
enum FigureMath {
    static func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }

    static func direction(_ degrees: Double) -> [Double] { [cos(radians(degrees)), sin(radians(degrees))] }

    static func subtract(_ a: [Double], _ b: [Double]) -> [Double] { zip(a, b).map { $0 - $1 } }

    static func dot(_ a: [Double], _ b: [Double]) -> Double { zip(a, b).map { $0 * $1 }.reduce(0, +) }

    static func length(_ v: [Double]) -> Double { dot(v, v).squareRoot() }

    static func normalize(_ v: [Double]) -> [Double] {
        let size = length(v)
        return size == 0 ? v : v.map { $0 / size }
    }

    static func lerp(_ a: [Double], _ b: [Double], _ t: Double) -> [Double] { zip(a, b).map { $0 + ($1 - $0) * t } }

    static func iso(_ p: [Double]) -> [Double] { [(p[0] - p[1]) * 3.0.squareRoot() / 2, (p[0] + p[1]) / 2 - p[2]] }

    static func square(_ side: Double) -> [[Double]] { [[0, 0, 0], [side, 0, 0], [side, side, 0], [0, side, 0]] }

    static func boxVertices(_ width: Double, _ depth: Double, _ height: Double) -> [[Double]] {
        [0, height].flatMap { z in [[0, 0, z], [width, 0, z], [width, depth, z], [0, depth, z]] }
    }

    /// A escala e as duas margens do desenho de 640 × 400 dentro do painel.
    static func fit(width: Double, height: Double) -> (scale: Double, left: Double, top: Double) {
        let scale = min(width / 640, height / 400)
        return (scale, (width - 640 * scale) / 2, (height - 400 * scale) / 2)
    }

    /// O que `toCamera` devolve com a base de azimute e elevação zero.
    static func toFrontCamera(_ p: [Double], eye: [Double]) -> [Double] {
        let step = subtract(p, eye)
        return [step[0], step[2], -step[1]]
    }

    static func clipPolygon(_ polygon: [[Double]], near: Double) -> [[Double]] {
        polygon.indices.flatMap { i -> [[Double]] in
            let a = polygon[i], b = polygon[(i + 1) % polygon.count]
            let kept = a[2] >= near ? [a] : []
            guard (a[2] >= near) != (b[2] >= near) else { return kept }
            return kept + [lerp(a, b, (near - a[2]) / (b[2] - a[2]))]
        }
    }

    static func focalLength(height: Double, field: Double) -> Double { height / 2 / tan(field / 2) }

    static func sphere(_ longitude: Double, _ latitude: Double) -> [Double] {
        [cos(latitude) * cos(longitude), cos(latitude) * sin(longitude), sin(latitude)]
    }

    /// Um lugar do equador num globo visto de longitude `center`, em graus: quanto ele fica à direita
    /// do centro, com raio 1, e o cosseno que diz de que lado está.
    static func equator(_ longitude: Double, center: Double) -> (right: Double, cosc: Double) {
        let turned = direction(longitude - center)
        return (turned[1], abs(turned[0]) < 1e-9 ? 0 : turned[0])
    }

    static func pointAt(_ route: [[Double]], _ distance: Double) -> [Double] {
        var left = max(distance, 0)
        for (a, b) in zip(route, route.dropFirst()) {
            let size = length(subtract(b, a))
            if size > 0, left <= size { return lerp(a, b, left / size) }
            left -= size
        }
        return route[route.count - 1]
    }
}
