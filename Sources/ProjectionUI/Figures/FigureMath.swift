import Foundation

struct CameraBasis: Equatable {
    var right, up, forward: [Double]
}

/// The calculations the figures draw. They're those of the reference pieces, and `FigureMathTests`
/// compares one with the other: a figure can't teach a number the piece doesn't return.
enum FigureMath {
    static func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }

    static func direction(_ degrees: Double) -> [Double] { [cos(radians(degrees)), sin(radians(degrees))] }

    static func subtract(_ a: [Double], _ b: [Double]) -> [Double] { zip(a, b).map { $0 - $1 } }

    static func add(_ a: [Double], _ b: [Double]) -> [Double] { zip(a, b).map { $0 + $1 } }

    static func scale(_ v: [Double], _ factor: Double) -> [Double] { v.map { $0 * factor } }

    static func dot(_ a: [Double], _ b: [Double]) -> Double { zip(a, b).map { $0 * $1 }.reduce(0, +) }

    static func length(_ v: [Double]) -> Double { dot(v, v).squareRoot() }

    static func normalize(_ v: [Double]) -> [Double] {
        let size = length(v)
        return size == 0 ? v : v.map { $0 / size }
    }

    static func cross(_ a: [Double], _ b: [Double]) -> [Double] {
        [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
    }

    static func faceNormal(_ a: [Double], _ b: [Double], _ c: [Double]) -> [Double] { cross(subtract(b, a), subtract(c, a)) }

    static func shade(_ normal: [Double], toLight: [Double], ambient: Double) -> Double {
        ambient + (1 - ambient) * max(0, dot(normalize(normal), normalize(toLight)))
    }

    /// The signed area of an outline on screen: positive when the corner list runs clockwise,
    /// because v goes down.
    static func signedArea(_ points: [[Double]]) -> Double {
        points.indices.reduce(0) { sum, i in
            let a = points[i], b = points[(i + 1) % points.count]
            return sum + (a[0] * b[1] - b[0] * a[1]) / 2
        }
    }

    /// The convex outline of a cloud of screen points, clockwise: a box's silhouette.
    static func hull(_ points: [[Double]]) -> [[Double]] {
        // In a straight-on view, corners on the same vertical arrive with x 1e−15 apart, and
        // ordering by x would lose one of them.
        let sorted = points.map { $0.map { ($0 * 1e6).rounded() / 1e6 } }.sorted { ($0[0], $0[1]) < ($1[0], $1[1]) }
        func chain(_ points: [[Double]]) -> [[Double]] {
            var kept: [[Double]] = []
            for p in points {
                while kept.count > 1, turn(kept[kept.count - 2], kept[kept.count - 1], p) <= 1e-9 { kept.removeLast() }
                kept.append(p)
            }
            return kept.dropLast()
        }
        return chain(sorted) + chain(sorted.reversed())
    }

    /// Which side `p` is on for someone walking from `a` to `b`: positive clockwise.
    private static func turn(_ a: [Double], _ b: [Double], _ p: [Double]) -> Double {
        (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
    }

    /// The part two convex outlines have in common: one is clipped by the line of each side of the other.
    static func overlap(_ shape: [[Double]], _ window: [[Double]]) -> [[Double]] {
        window.indices.reduce(shape) { shape, i in
            let a = window[i], b = window[(i + 1) % window.count]
            return shape.indices.flatMap { k -> [[Double]] in
                let p = shape[k], q = shape[(k + 1) % shape.count], inP = turn(a, b, p), inQ = turn(a, b, q)
                let kept = inP >= 0 ? [p] : []
                return (inP >= 0) == (inQ >= 0) ? kept : kept + [lerp(p, q, inP / (inP - inQ))]
            }
        }
    }

    static func lerp(_ a: [Double], _ b: [Double], _ t: Double) -> [Double] { zip(a, b).map { $0 + ($1 - $0) * t } }

    static func iso(_ p: [Double]) -> [Double] { [(p[0] - p[1]) * 3.0.squareRoot() / 2, (p[0] + p[1]) / 2 - p[2]] }

    static func square(_ side: Double) -> [[Double]] { [[0, 0, 0], [side, 0, 0], [side, side, 0], [0, side, 0]] }

    static func boxVertices(_ width: Double, _ depth: Double, _ height: Double) -> [[Double]] {
        [0, height].flatMap { z in [[0, 0, z], [width, 0, z], [width, depth, z], [0, depth, z]] }
    }

    /// The six faces of `box`: the base, the lid and the walls y = 0, x = width, y = depth and x = 0.
    static let boxFaces = [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]

    /// The scale and the two margins of the 640 × 400 drawing inside the panel.
    static func fit(width: Double, height: Double) -> (scale: Double, left: Double, top: Double) {
        let scale = min(width / 640, height / 400)
        return (scale, (width - 640 * scale) / 2, (height - 400 * scale) / 2)
    }

    /// The isometric camera's elevation: that of the point (1, 1, 1) seen from the origin.
    static let isoElevation = asin(1 / 3.0.squareRoot()) * 180 / .pi

    static func cameraBasis(_ azimuth: Double, _ elevation: Double) -> CameraBasis {
        let a = direction(azimuth), e = direction(elevation)
        return CameraBasis(right: [a[0], -a[1], 0], up: [-a[1] * e[1], -a[0] * e[1], e[0]], forward: [-a[1] * e[0], -a[0] * e[0], -e[1]])
    }

    /// The same camera with the two turns in the wrong order: turns around Z and only then tilts
    /// around the world's X.
    static func swappedBasis(_ azimuth: Double, _ elevation: Double) -> CameraBasis {
        let flat = cameraBasis(azimuth, 0)
        return CameraBasis(right: turnX(flat.right, elevation), up: turnX(flat.up, elevation), forward: turnX(flat.forward, elevation))
    }

    /// The angle of the world's Z to the top of the screen, which is that of the horizon to level.
    /// From above or below the world's Z is a point on screen: there's no horizon to tilt, and the
    /// calculation would give the angle of the rounding error.
    static func horizonSlope(_ basis: CameraBasis) -> Double {
        hypot(basis.right[2], basis.up[2]) < 1e-3 ? 0 : atan2(basis.right[2], basis.up[2])
    }

    /// How much the horizon tilts in the image, in degrees.
    static func horizonTilt(_ basis: CameraBasis) -> Double { abs(horizonSlope(basis)) * 180 / .pi }

    static func turnZ(_ p: [Double], _ degrees: Double) -> [Double] { turned(p, 0, 1, degrees) }

    static func turnX(_ p: [Double], _ degrees: Double) -> [Double] { turned(p, 1, 2, degrees) }

    /// The rotation on a pair of axes: x steps on the first rotated arrow and y steps on the second.
    private static func turned(_ p: [Double], _ i: Int, _ j: Int, _ degrees: Double) -> [Double] {
        let first = direction(degrees), second = direction(degrees + 90)
        var q = p
        q[i] = p[i] * first[0] + p[j] * second[0]
        q[j] = p[i] * first[1] + p[j] * second[1]
        return q
    }

    static func toCamera(_ p: [Double], eye: [Double], basis: CameraBasis) -> [Double] {
        let step = subtract(p, eye)
        return [dot(step, basis.right), dot(step, basis.up), dot(step, basis.forward)]
    }

    static func projectOrtho(_ p: [Double], scale: Double, center: [Double]) -> [Double] {
        [center[0] + scale * p[0], center[1] - scale * p[1]]
    }

    static func projectPerspective(_ p: [Double], focal: Double, center: [Double]) -> [Double] {
        [center[0] + focal * p[0] / p[2], center[1] - focal * p[1] / p[2]]
    }

    /// What `toCamera` returns with the basis of azimuth and elevation zero.
    static func toFrontCamera(_ p: [Double], eye: [Double]) -> [Double] {
        let step = subtract(p, eye)
        return [step[0], step[2], -step[1]]
    }

    static func clipSegment(_ a: [Double], _ b: [Double], near: Double) -> [[Double]]? {
        guard a[2] >= near || b[2] >= near else { return nil }
        guard a[2] < near || b[2] < near else { return [a, b] }
        let cut = lerp(a, b, (near - a[2]) / (b[2] - a[2]))
        return a[2] >= near ? [a, cut] : [cut, b]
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

    /// A place on the equator of a globe seen from longitude `center`, in degrees: how far it is to
    /// the right of center, with radius 1, and the cosine that says which side it's on.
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
