import Foundation
import LearnCore
import PieceCore
import Testing
@testable import ProjectionCore

/// From map to globe: projection and visibility are checked separately, because two different
/// places can land on the same pixel and only visibility tells them apart.

private let tolerance = 1e-9
private let half3 = 3.0.squareRoot() / 2

private func numbers(_ expression: String) async throws -> [Double] {
    let value = try await engine.evaluate(expression)
    return try #require(value.array?.compactMap(\.number) ?? value.number.map { [$0] }, "\(expression) → \(value)")
}

private func close(_ a: [Double], _ b: [Double], _ tolerance: Double = tolerance) -> Bool {
    a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) <= tolerance }
}

/// The globe view centered at (λ₀, φ₀), radius 100 and screen center at (320, 200).
private func view(_ longitude: Double = 0, _ latitude: Double = 0) -> String {
    "globeView(\(longitude), \(latitude), [320, 200], 100)"
}

private func place(_ longitude: Double, _ latitude: Double) -> String {
    "sphere(radians(\(longitude)), radians(\(latitude)))"
}

@Test func theInitialViewHasTheVectorsOfTheLesson() async throws {
    #expect(close(try await numbers("\(view()).right"), [0, 1, 0]))
    #expect(close(try await numbers("\(view()).up"), [0, 0, 1]))
    #expect(close(try await numbers("\(view()).toEye"), [1, 0, 0]))
    // For any center, the vector toward the viewer is the location of the view's center itself.
    for (longitude, latitude) in [(30.0, 0.0), (-100, 45), (170, -80)] {
        #expect(close(try await numbers("\(view(longitude, latitude)).toEye"), try await numbers(place(longitude, latitude))))
    }
}

@Test func thirtyAndOneFiftyDegreesProjectToTheSamePixel() async throws {
    #expect(close(try await numbers("onGlobe(\(view()), \(place(30, 0)))"), [370, 200]))
    #expect(close(try await numbers("onGlobe(\(view()), \(place(150, 0)))"), [370, 200]))
}

@Test func thirtyAndOneFiftyDegreesDifferOnlyInVisibility() async throws {
    #expect(close(try await numbers("dot(\(place(30, 0)), \(view()).toEye)"), [half3]))
    #expect(close(try await numbers("dot(\(place(150, 0)), \(view()).toEye)"), [-half3]))
}

@Test func ninetyDegreesIsOnTheRimAndOneEightyIsHiddenAtTheCenter() async throws {
    for longitude in [90.0, -90] {
        let at = try await numbers("onGlobe(\(view()), \(place(longitude, 0)))")
        #expect(abs(hypot(at[0] - 320, at[1] - 200) - 100) <= tolerance)
        // The residue of cos 90° becomes zero, and a place on the edge counts as visible.
        #expect(try await numbers("horizon(dot(\(place(longitude, 0)), \(view()).toEye))") == [0])
    }
    #expect(close(try await numbers("onGlobe(\(view()), \(place(180, 0)))"), [320, 200]))
    #expect(close(try await numbers("horizon(dot(\(place(180, 0)), \(view()).toEye))"), [-1]))
    #expect(try await numbers("[horizon(1.0000000001), horizon(-1.0000000001), horizon(-3e-17), horizon(4e-12)]") == [1, -1, 0, 0])
}

@Test func thePoleIsOnePointForAnyLongitude() async throws {
    let pole = try await numbers(place(0, 90))
    #expect(close(pole, [0, 0, 1]))
    for longitude in [-180.0, -37, 90, 163] {
        #expect(close(try await numbers(place(longitude, 90)), pole))
        #expect(close(try await numbers("onGlobe(\(view(20, 10)), \(place(longitude, 90)))"), try await numbers("onGlobe(\(view(20, 10)), \(place(0, 90)))")))
    }
}

/// The dot product with the viewer vector and the expanded formula are the same number, with the
/// view turned any way.
@Test func theDotProductMatchesTheExpandedFormulaAfterTurning() async throws {
    let radians = Double.pi / 180
    for (lambda0, phi0) in [(0.0, 0.0), (40, 25), (-150, -60), (90, 89)] {
        for (lambda, phi) in [(30.0, 0.0), (150, 0), (-46.6, -23.5), (10, 80), (-170, -5)] {
            let expanded = sin(phi0 * radians) * sin(phi * radians)
                + cos(phi0 * radians) * cos(phi * radians) * cos((lambda - lambda0) * radians)
            let dotted = try await numbers("dot(\(place(lambda, phi)), \(view(lambda0, phi0)).toEye)")
            #expect(close(dotted, [expanded], 1e-12), "vista (\(lambda0), \(phi0)), lugar (\(lambda), \(phi))")
        }
    }
}

// MARK: The transition

private func transition(flat: String = "[120, 80]", globe: String = "[400, 260]", cosc: Double, t: Double, rim: Bool) -> String {
    "transition(\(flat), \(globe), \(cosc), [320, 200], 100, \(t), \(rim))"
}

@Test func frontPointsInterpolateAndBothEndsAreExact() async throws {
    for rim in [false, true] {
        #expect(close(try await numbers(transition(cosc: 0.4, t: 0, rim: rim)), [120, 80]))
        #expect(close(try await numbers(transition(cosc: 0.4, t: 1, rim: rim)), [400, 260]))
        #expect(close(try await numbers(transition(cosc: 0.4, t: 0.25, rim: rim)), [190, 125]))
        // At instant zero the map is whole, including the back side and the antipode.
        #expect(close(try await numbers(transition(cosc: -0.5, t: 0, rim: rim)), [120, 80]))
        #expect(close(try await numbers(transition(cosc: -1, t: 0, rim: rim)), [120, 80]))
    }
}

@Test func theStudiedVersionDropsTheBackSideAlmostAtOnce() async throws {
    #expect(close(try await numbers(transition(cosc: -0.5, t: 0.005, rim: false)), [120, 80]))
    #expect(try await engine.evaluate(transition(cosc: -0.5, t: 0.01, rim: false)) == .null)
    #expect(try await engine.evaluate(transition(cosc: -0.001, t: 0.5, rim: false)) == .null)
}

/// In the local variant, a place with cosc = −0.5 has deadline 0.5: it is halfway to the edge at t
/// = 0.25 and vanishes at t = 0.5.
@Test func theLocalVariantWalksToTheRimByItsDeadline() async throws {
    // The flat point is left of center, at a distance of 200: the edge is at (220, 200).
    let flat = "[120, 200]"
    #expect(close(try await numbers(transition(flat: flat, cosc: -0.5, t: 0.25, rim: true)), [170, 200]))
    #expect(close(try await numbers(transition(flat: flat, cosc: -0.5, t: 0.4999, rim: true)), [219.98, 200], 1e-6))
    #expect(try await engine.evaluate(transition(flat: flat, cosc: -0.5, t: 0.5, rim: true)) == .null)
    #expect(try await engine.evaluate(transition(flat: flat, cosc: -0.5, t: 0.9, rim: true)) == .null)
    // Rewinding time retraces the same path: the position depends only on t.
    let forward = try await numbers(transition(flat: flat, cosc: -0.5, t: 0.1, rim: true))
    _ = try await numbers(transition(flat: flat, cosc: -0.5, t: 0.45, rim: true))
    #expect(try await numbers(transition(flat: flat, cosc: -0.5, t: 0.1, rim: true)) == forward)
}

@Test func theAntipodeAndTheCenterNeverDivideByZero() async throws {
    // Antipode: deadline zero. It vanishes right after zero, without dividing by it.
    #expect(try await engine.evaluate(transition(cosc: -1, t: 1e-9, rim: true)) == .null)
    #expect(try await engine.evaluate(transition(cosc: -1.0000001, t: 0.3, rim: true)) == .null)
    // A flat point dead center has no direction to the edge: the +u direction applies.
    let centered = try await numbers(transition(flat: "[320, 200]", cosc: -0.5, t: 0.25, rim: true))
    #expect(close(centered, [370, 200]))
    let finite = centered.allSatisfy { $0.isFinite }
    #expect(finite)
}

/// Entering the globe and coming back doesn't touch the board scene: the camera, the instant and
/// the step stay.
@Test func globeFramesLeaveTheBoardSceneAlone() async throws {
    var scene = LabScene()
    scene.enter(10)
    scene.camera.azimuth = 110
    scene.time = 3.25
    let board = try await engine.frame(scene, mine: [], language: .en)
    var globe = scene
    globe.globe.stage = 3
    globe.globe.longitude = 80
    _ = try await engine.frame(globe, mine: [], language: .en)
    globe.globe.stage = 0
    #expect(try await engine.frame(globe, mine: [], language: .en).shapes == board.shapes)
}

@Test func bothPanelsTraceTheChosenPointWithoutMixingTheirMaps() async throws {
    var scene = LabScene()
    scene.enter(10)
    scene.globe.stage = 4
    scene.globe.zoom = 2.5
    let frame = try await engine.frame(scene, mine: [], language: .en)
    let paths = frame.shapes.filter { $0.kind == .line && $0.dashed == true && $0.width == 2 }
    #expect(paths.count == 2)
    for (index, path) in paths.enumerated() {
        let center = index == 0 ? 165.0 : 475.0
        #expect(close(path.points[0], [center + 48 * .pi / 6, 212]))
        #expect(close(path.points[1], [center + 65, 212]))
    }
    #expect(frame.shapes.filter { $0.kind == .dot }.allSatisfy { (0...640).contains($0.points[0][0]) })
}
