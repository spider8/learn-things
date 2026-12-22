import Foundation
import LearnCore
import PieceCore
import Testing
@testable import ProjectionCore
@testable import ProjectionUI

private func numbers(_ value: JSONValue) -> [Double] {
    if let number = value.number { return [number] }
    return value.array?.flatMap(numbers) ?? []
}

/// O que a figura desenha é o que a peça de referência devolve.
private func matches(_ expression: String, _ expected: [Double], _ location: SourceLocation = #_sourceLocation) async throws {
    let actual = numbers(try await engine.evaluate(expression))
    #expect(actual.count == expected.count && zip(actual, expected).allSatisfy { abs($0 - $1) < 1e-9 },
            "\(expression): \(actual), \(expected)", sourceLocation: location)
}

@Test func planeFiguresFollowThePieces() async throws {
    for (width, height) in [(1000.0, 400.0), (320, 600), (640, 400)] {
        let fit = FigureMath.fit(width: width, height: height)
        try await matches("toPanel([100, 100], VIEW, { width: \(width), height: \(height) })", [fit.left + 100 * fit.scale, fit.top + 100 * fit.scale])
    }
    try await matches("subtract([300, 160], [60, 90])", FigureMath.subtract([300, 160], [60, 90]))
    try await matches("lengthOf([240, 70])", [FigureMath.length([240, 70])])
    for t in [-0.25, 0, 0.5, 1.25] { try await matches("lerpPoint([60, 90], [300, 160], \(t))", FigureMath.lerp([60, 90], [300, 160], t)) }
}

@Test func tiltAndVolumeFiguresFollowThePieces() async throws {
    for angle in [-90.0, 0, 30, 150] { try await matches("direction(\(angle))", FigureMath.direction(angle)) }
    try await matches("square(100)", FigureMath.square(100).flatMap { $0 })
    try await matches("projectIso([2, 3, 5])", FigureMath.iso([2, 3, 5]))
    try await matches("box(2, 3, 5).vertices", FigureMath.boxVertices(2, 3, 5).flatMap { $0 })
    try await matches("dot([1, -1, 0], [1, 1, 1])", [FigureMath.dot([1, -1, 0], [1, 1, 1])])
    for v in [[3.0, 0, 4], [1.5, 0, 2], [0, 0, 0]] { try await matches("normalize(\(v))", FigureMath.normalize(v)) }
    for face in FacingCase.allCases where face != .edge {
        try await matches("(() => { const b = box(2, 3, 5); return faceNormal(...b.faces[\(face == .base ? 0 : 1)].slice(0, 3).map((i) => b.vertices[i])); })()", face.normal)
    }
}

@Test func cameraFiguresFollowThePieces() async throws {
    for x in [-2.0, 0, 2] {
        try await matches("toCamera([3, 4, 5], [\(x), 10, 0], cameraBasis(0, 0))", FigureMath.toFrontCamera([3, 4, 5], eye: [x, 10, 0]))
    }
    for near in [0.5, 1, 1.7] {
        let cut = FigureMath.lerp([0, 0, -1], [6, 3, 2], (near + 1) / 3)
        try await matches("clipSegment([0, 0, -1], [6, 3, 2], \(near))", cut + [6, 3, 2])
    }
    for shape in ClipCase.allCases {
        try await matches("clipPolygon(\(shape.triangle), 1)", FigureMath.clipPolygon(shape.triangle, near: 1).flatMap { $0 })
    }
    for field in [30.0, 60, 90] {
        try await matches("focalLength(400, radians(\(field)))", [FigureMath.focalLength(height: 400, field: FigureMath.radians(field))])
    }
    for depth in [100, 900] { try await matches("projectOrtho([10, 5, \(depth)], 2, [320, 200])", [340, 190]) }
}

@Test func globeAndRouteFiguresFollowThePieces() async throws {
    try await matches("sphere(1.2, 0.7)", FigureMath.sphere(1.2, 0.7))
    for (place, center) in [(30.0, 0.0), (150, 0), (30, 120), (150, -60)] {
        let spot = FigureMath.equator(place, center: center)
        try await matches("(() => { const v = globeView(\(center), 0, [0, 0], 1), p = sample(\(place), 0).p; return [dot(p, v.right), horizon(dot(p, v.toEye))]; })()",
                          [spot.right, spot.cosc])
    }
    let route = RouteFigure.route
    try await matches("pathLength(\(route))", [70])
    for distance in [-10.0, 0, 15, 30, 50, 70, 80] {
        try await matches("pointAt(\(route), \(distance))", FigureMath.pointAt(route, distance))
    }
}
