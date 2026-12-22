import LearnCore
import PieceCore
import Testing
@testable import ProjectionCore
@testable import ProjectionUI

@Test func isoWeightsAreTheProjectionOfOneStepOnEachAxis() async throws {
    #expect(CameraFigures.isoColumns.map(\.axis) == ["x", "y", "z"])
    for (step, column) in zip(["[1, 0, 0]", "[0, 1, 0]", "[0, 0, 1]"], CameraFigures.isoColumns) {
        let value = try #require(try await engine.evaluate("projectIso(\(step))").array?.compactMap(\.number))
        #expect(abs(value[0] - column.u) < 1e-9 && abs(value[1] - column.v) < 1e-9, "\(column.axis): \(value)")
    }
}

@Test(arguments: [(400.0, 50.0), (800.0, 25.0)])
func glassOffsetIsWhatThePerspectiveProjects(depth: Double, expected: Double) async throws {
    let value = try #require(try await engine.evaluate("projectPerspective([100, 0, \(depth)], 200, [0, 0])").array?.compactMap(\.number))
    #expect(abs(value[0] - expected) < 1e-9)
    #expect(CameraFigures.glassOffset(x: 100, focal: 200, depth: depth) == expected)
}
