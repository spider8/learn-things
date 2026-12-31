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

/// What the figure draws is what the reference piece returns.
func matches(_ expression: String, _ expected: [Double], _ location: SourceLocation = #_sourceLocation) async throws {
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
    for point in [[40.0, 40, 15], [15, 15, 15], [-60, 5, 20]] {
        let shares = IsoFigures.shares(point)
        try await matches("projectIso(\(point))", [shares.u.reduce(0, +), shares.v.reduce(0, +)])
    }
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

/// The camera that orbits the 3D scenes is the learner's, with both projections and the clipping of an edge.
@Test func theOrbitCameraFollowsThePieces() async throws {
    let point = [40.0, 0, 30], eye = [94.0, 162.8, 68.4]
    for (azimuth, elevation) in [(0.0, 0.0), (45, FigureMath.isoElevation), (30, 20), (0, 90), (-135, 60)] {
        let basis = FigureMath.cameraBasis(azimuth, elevation)
        try await matches("(() => { const b = cameraBasis(\(azimuth), \(elevation)); return [b.right, b.up, b.forward]; })()", basis.right + basis.up + basis.forward)
        let seen = FigureMath.toCamera(point, eye: eye, basis: basis)
        try await matches("toCamera(\(point), \(eye), cameraBasis(\(azimuth), \(elevation)))", seen)
        try await matches("projectOrtho(\(seen), 27, [130, 120])", FigureMath.projectOrtho(seen, scale: 27, center: [130, 120]))
        let lens = OrbitLens(OrbitView(azimuth: azimuth, elevation: elevation), target: eye, scale: 27, middle: CGPoint(x: 130, y: 120))
        try await matches("projectOrtho(toCamera(\(point), \(eye), cameraBasis(\(azimuth), \(elevation))), 27, [130, 120])", [lens.point(point).x, lens.point(point).y])
        #expect(abs(lens.depth(point) - seen[2]) < 1e-9)
    }
    try await matches("projectPerspective([10, 5, 100], 200, [320, 200])", FigureMath.projectPerspective([10, 5, 100], focal: 200, center: [320, 200]))
    for (a, b) in [([0.0, 0, -1], [6.0, 3, 2]), ([6, 3, 2], [0, 0, -1]), ([1, 1, 3], [2, 2, 4])] {
        try await matches("clipSegment(\(a), \(b), 1)", try #require(FigureMath.clipSegment(a, b, near: 1)).flatMap { $0 })
    }
    #expect(FigureMath.clipSegment([0, 0, -1], [1, 0, 0.5], near: 1) == nil)
    try await matches("box(2, 3, 5).faces", FigureMath.boxFaces.flatMap { $0.map(Double.init) })
    try await matches("cross([1, 2, 3], [4, 5, 6])", FigureMath.cross([1, 2, 3], [4, 5, 6]))
    try await matches("shade([0, 0, 6], [0, 8.66, 5], 0.2)", [FigureMath.shade([0, 0, 6], toLight: [0, 8.66, 5], ambient: 0.2)])
}

/// Dragging rotates as in the pocket projector: the turn goes from 180° to −180°, and the camera
/// doesn't go below the floor.
@Test func draggingTurnsLikeTheLab() {
    let start = OrbitView(azimuth: -170, elevation: 10)
    #expect(start.turned(by: CGSize(width: 50, height: 25)) == OrbitView(azimuth: 170, elevation: 20))
    #expect(start.turned(by: CGSize(width: 0, height: -900)).elevation == 0)
    #expect(start.turned(by: CGSize(width: 0, height: 900)).elevation == 90)
}

/// The sign of the product and the area of the outline on screen are the same number, in any view.
/// The values are those in the text.
@Test func theAreaOnScreenIsTheDotProductWithTheEye() async throws {
    let views: [(OrbitView, [Double])] = [
        (.isometric, [-3.464, 3.464, -5.774, 8.660, 5.774, -8.660]),
        (OrbitView(azimuth: 0, elevation: 20), [-2.052, 2.052, -9.397, 0, 9.397, 0]),
        (OrbitView(azimuth: 135, elevation: 20), [-2.052, 2.052, 6.645, 9.967, -6.645, -9.967]),
        (.above, [-6, 6, 0, 0, 0, 0]),
    ]
    for (view, expected) in views {
        let toEye = OrbitLens(view, scale: 1, middle: .zero).toEye
        for face in 0..<6 {
            let product = StudyBox.product(face, view)
            #expect(abs(product - expected[face]) < 5e-4 && abs(product - StudyBox.areaOnScreen(face, view)) < 1e-9, "\(view) \(face): \(product)")
            #expect(try await engine.evaluate("isFacing(\(StudyBox.normals[face]), \(toEye))").bool == (product > 0))
        }
    }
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

// MARK: Painting, clipping by shape and deciding per pixel

/// How many points of a one-unit grid come out with the wrong bar, measuring the depth on each
/// face. The painter figures predict the same from silhouettes alone.
private func wrongPixels(_ blocks: [Block], order: [Int], _ lens: OrbitLens, reach: Int = 170) -> Int {
    struct Face { let owner: Int; let ring: [[Double]]; let at: [Double]; let normal: [Double] }
    let faces = blocks.enumerated().flatMap { owner, block in
        FigureMath.boxFaces.map { face in face.map { block.corners[$0] } }.compactMap { ring -> Face? in
            let normal = FigureMath.faceNormal(ring[0], ring[1], ring[2])
            guard lens.facing(normal) > 0 else { return nil }
            return Face(owner: owner, ring: ring.map { let p = lens.point($0); return [p.x, p.y] }, at: ring[0], normal: normal)
        }
    }
    let turn = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) }), toEye = lens.toEye
    var wrong = 0
    for x in -reach...reach {
        for y in -reach...reach {
            var nearest: (depth: Double, owner: Int)?, last: Int?
            // The world point that is on screen at (x, y), on the plane through the origin. Off the
            // integers: in the straight views the edge between two bars falls on them, and there
            // neither one wins.
            let u = Double(x) + 0.37, v = Double(y) + 0.41, onScreen = FigureMath.add(FigureMath.scale(lens.basis.right, u), FigureMath.scale(lens.basis.up, -v))
            for face in faces {
                let inside = face.ring.indices.allSatisfy { i in
                    let a = face.ring[i], b = face.ring[(i + 1) % 4]
                    return (b[0] - a[0]) * (v - a[1]) - (b[1] - a[1]) * (u - a[0]) >= 0
                }
                guard inside else { continue }
                let towardEye = FigureMath.dot(FigureMath.subtract(face.at, onScreen), face.normal) / FigureMath.dot(toEye, face.normal)
                if nearest == nil || towardEye > nearest!.depth { nearest = (towardEye, face.owner) }
                if last == nil || turn[face.owner]! > turn[last!]! { last = face.owner }
            }
            if let nearest, nearest.owner != last { wrong += 1 }
        }
    }
    return wrong
}

private func plain(_ view: OrbitView) -> OrbitLens { OrbitLens(view, scale: 1, middle: .zero) }

private func area(_ mistakes: [Painter.Mistake]) -> Double { mistakes.reduce(0) { $0 + abs(FigureMath.signedArea($1.patch)) } }

/// Seen from one side, the box's silhouette is a whole rectangle, at any of the four 90° turns.
@Test func theOutlineOfABoxSeenHeadOnIsAWholeRectangle() {
    let block = Block(origin: [-60, 14, -6], size: [70, 12, 12]), tilt = 20 * Double.pi / 180
    for azimuth in [-180.0, -90, 0, 90, 180] {
        let wide = azimuth.truncatingRemainder(dividingBy: 180) == 0, across = wide ? 70.0 : 12, along = wide ? 12.0 : 70
        let outline = block.outline(plain(OrbitView(azimuth: azimuth, elevation: 20)))
        #expect(outline.count == 4)
        #expect(abs(FigureMath.signedArea(outline) - across * (12 * cos(tilt) + along * sin(tilt))) < 1e-3, "\(azimuth): \(outline)")
    }
    #expect(abs(FigureMath.signedArea(FigureMath.overlap([[0, 0], [10, 0], [10, 10], [0, 10]], [[5, 5], [20, 5], [20, 20], [5, 20]])) - 25) < 1e-9)
}

/// In the three-bar cycle no order is right, and the cut at x = 10 solves it. The predicted area is
/// the one a pixel grid measures.
@Test func theCycleHasNoRightOrderUntilABarIsCut() {
    let lens = plain(.isometric)
    let crossings = BarCycle.orders.map { Painter.mistakes(BarCycle.bars, order: $0, lens).count }
    #expect(crossings == [1, 1, 1, 2, 2, 2])
    for order in BarCycle.orders {
        let measured = Double(wrongPixels(BarCycle.bars, order: order, lens)), predicted = area(Painter.mistakes(BarCycle.bars, order: order, lens))
        #expect(abs(measured - predicted) < 0.03 * predicted, "\(order): \(measured), \(predicted)")
    }
    #expect(Painter.safeOrder(BarCycle.bars, lens) == nil)
    #expect(Painter.safeOrder(BarCycle.cut, lens) == [0, 1, 2, 3])
    #expect(wrongPixels(BarCycle.cut, order: [0, 1, 2, 3], lens) == 0)
}

/// From above and from the front one order works, and the figure can't say that none does.
@Test(arguments: [OrbitView.above, .front]) func aFlatViewOfTheBarsHasARightOrder(_ view: OrbitView) throws {
    let lens = plain(view), wrong = BarCycle.orders.map { Painter.mistakes(BarCycle.bars, order: $0, lens).count }
    #expect(wrong.contains(0) && wrong.contains { $0 > 0 }, "\(wrong)")
    let order = try #require(Painter.safeOrder(BarCycle.bars, lens))
    #expect(Painter.mistakes(BarCycle.bars, order: order, lens).isEmpty)
}

/// Rotating the scene, the cut bar still has an order, and every order with no predicted error gets
/// no pixel wrong.
@Test func theCutBarHasAnOrderFromEverySide() throws {
    for azimuth in stride(from: -180.0, to: 180, by: 15) {
        for elevation in [0.0, 5, 20, 35, 60, 90] {
            let lens = plain(OrbitView(azimuth: azimuth, elevation: elevation))
            let order = try #require(Painter.safeOrder(BarCycle.cut, lens), "\(azimuth), \(elevation)")
            #expect(Painter.mistakes(BarCycle.cut, order: order, lens).isEmpty)
            if elevation == 20 { #expect(wrongPixels(BarCycle.cut, order: order, lens, reach: 90) <= 4, "\(azimuth)") }
        }
    }
}

@Test func theBarIsPaintedOverTheCubeUntilItIsSplit() async throws {
    let lens = plain(.isometric)
    for split in [false, true] {
        let blocks = BarAndCube.blocks(split: split), depths = blocks.map { BarAndCube.depth($0, lens) }
        let order = Painter.byCenter(blocks, lens)
        #expect(zip(depths, split ? [65, 15, -35, -85, 25] : [-10, 25]).allSatisfy { abs($0 - $1) < 1e-9 }, "\(depths)")
        #expect(try await engine.evaluate("paintOrder(\(depths))").array?.compactMap(\.number) == order.map(Double.init))
        #expect(Painter.mistakes(blocks, order: order, lens).map(\.hidden) == (split ? [] : [1]))
        #expect((wrongPixels(blocks, order: order, lens) == 0) == split)
    }
}

/// The hidden fraction of the L's inner wall, and none in the box.
@Test func onlyTheHollowShapeHidesAFacingWall() {
    for (view, share) in [(OrbitView.isometric, 0.0), (OrbitView(azimuth: 120, elevation: 20), 0.48), (OrbitView(azimuth: 135, elevation: 20), 0.79)] {
        #expect(abs(StudyPlan.ell.hiddenShare(4, plain(view)) - share) < 0.006, "\(view): \(StudyPlan.ell.hiddenShare(4, plain(view)))")
        #expect(StudyPlan.box.faces.indices.allSatisfy { StudyPlan.box.hiddenShare($0, plain(view)) == 0 })
    }
    #expect(StudyPlan.ell.isFacing(4, plain(OrbitView(azimuth: 135, elevation: 20))))
}

@Test func theOrderOfTheRingChangesOnlyItsDirectionOrItsCrossing() {
    #expect(abs(RingOrder().area - 8660.254) < 1e-3)
    #expect(abs(RingOrder(order: [0, 3, 2, 1]).area + 8660.254) < 1e-3)
    #expect(RingOrder(order: [0, 2, 1, 3]).area == 0)
    #expect(RingOrder(order: [0, 2, 1, 3]).edges.map { (RingOrder.length($0) * 10).rounded() / 10 } == [141.4, 100, 141.4, 100])
}

@Test func theLineOfSightCollapsesOnlyInTheIsometric() {
    #expect(SightLine.places(.isometric) == 1)
    #expect(SightLine.places(.above) == 5)
    #expect(SightLine.places(.front) == 5)
}

/// The same second at 30, 60 and 120 frames.
@Test func onlyTheFixedStepDependsOnTheDisplay() {
    let rates = [30, 60, 120]
    #expect(rates.map { MotionRule.perFrame.position(frames: $0, rate: $0) } == [60, 120, 240])
    #expect(rates.map { MotionRule.timesDelta.position(frames: $0, rate: $0) } == [120, 120, 120])
    #expect(rates.map { MotionRule.fromClock.position(frames: $0, rate: $0) } == [120, 120, 120])
    #expect(MotionRule.timesDelta.stored(frames: 60) == 60 && MotionRule.fromClock.stored(frames: 60) == 0)
}

// MARK: Rotating

private func near(_ a: [Double], _ b: [Double], _ slack: Double = 1e-9) -> Bool { zip(a, b).allSatisfy { abs($0 - $1) < slack } }

/// The turns in the text. The math is that of the two arrows of `direction`, which the learner's
/// piece returns.
@Test func turningFollowsTheTwoArrows() async throws {
    for (angle, expected) in [(30.0, [24.641, 37.321, 7]), (90, [-20, 40, 7]), (180, [-40, -20, 7]), (0, [40, 20, 7])] {
        let turned = FigureMath.turnZ([40, 20, 7], angle)
        #expect(near(turned, expected, 5e-4), "\(angle): \(turned)")
        try await matches("(() => { const [a, b] = [direction(\(angle)), direction(\(angle) + 90)]; return [40 * a[0] + 20 * b[0], 40 * a[1] + 20 * b[1]]; })()", Array(turned.prefix(2)))
    }
    #expect(near(FigureMath.turnX(FigureMath.turnZ([1, 0, 0], 90), 90), [0, 0, 1]))
    #expect(near(FigureMath.turnZ(FigureMath.turnX([1, 0, 0], 90), 90), [0, 1, 0]))
}

@Test func turningAndMovingInBothOrders() {
    let corner = TurnAndMove.corner
    #expect(near(TurnAndMove().place(corner, 1), [0, 10, 0]) && near(TurnAndMove().place(corner, 2), [100, 10, 0]))
    let moved = TurnAndMove(turnFirst: false)
    #expect(near(moved.place(corner, 1), [110, 0, 0]) && near(moved.place(corner, 2), [0, 110, 0]))
}

/// The course's camera is the one that tilts and then turns around, and only it keeps the horizon level.
@Test func onlyTheSwappedOrderTiltsTheHorizon() {
    for (azimuth, elevation, tilt) in [(45.0, FigureMath.isoElevation, 26.565), (30, 20, 10.314), (45, 20, 14.433), (80, 20, 19.720), (0, 50, 0), (60, 0, 0)] {
        let right = FigureMath.cameraBasis(azimuth, elevation), swapped = FigureMath.swappedBasis(azimuth, elevation)
        #expect(FigureMath.horizonTilt(right) < 1e-9)
        #expect(abs(FigureMath.horizonTilt(swapped) - tilt) < 1e-3, "\(azimuth), \(elevation)")
        // Tilting the front camera about X and then turning around Z is the piece's basis. The
        // azimuth grows from Y toward X.
        let tilted = FigureMath.cameraBasis(0, elevation)
        #expect(near(FigureMath.turnZ(tilted.right, -azimuth), right.right) && near(FigureMath.turnZ(tilted.up, -azimuth), right.up) && near(FigureMath.turnZ(tilted.forward, -azimuth), right.forward))
        #expect(near(FigureMath.turnX(FigureMath.cameraBasis(0, 0).up, elevation), tilted.up) && near(FigureMath.turnX(FigureMath.cameraBasis(0, 0).forward, elevation), tilted.forward))
    }
}

// MARK: One number per pixel

/// Each pixel's depth is that of the point on the edge that `projectPerspective` takes to it, and
/// order doesn't change who stays.
@Test func eachPixelKeepsTheNearestDepth() async throws {
    let line = DepthLine()
    for (i, u) in DepthLine.pixels.enumerated() {
        let depth = line.depth(.edge, i), t = (depth - 100) / 300, x = FigureMath.lerp(DepthLine.near, DepthLine.far, t)[0]
        try await matches("projectPerspective([\(x), 0, \(depth)], 200, [0, 0])", [u, 0])
    }
    func winners(_ line: DepthLine) -> [DepthLine.Face?] { line.kept(after: 16).map { $0?.face } }
    #expect(winners(line) == Array(repeating: .edge, count: 4) + Array(repeating: .wall, count: 4))
    #expect(winners(DepthLine(reciprocal: false)) == Array(repeating: .edge, count: 2) + Array(repeating: .wall, count: 6))
    for wall in stride(from: 110.0, through: 330, by: 10) {
        #expect(winners(DepthLine(wall: wall)) == winners(DepthLine(wall: wall, wallFirst: false)))
        // "Only 2 of the 8": in a straight line the edge always wins less, and with the wall very
        // close it wins none.
        let straight = DepthLine(wall: wall, reciprocal: false), won = winners(straight).filter { $0 == .edge }.count
        #expect(won < winners(DepthLine(wall: wall)).filter { $0 == .edge }.count)
        for lang in AppLanguage.allCases {
            let note = straight.note(16, lang)
            #expect(won == 0 ? !note.contains("0 ") : note.contains(" \(won) "), "\(note)")
        }
    }
    #expect(line.kept(after: 0).allSatisfy { $0 == nil })
}

@Test func theStoredDepthCrowdsNearTheEye() {
    let values = [20.0, 100, 500].map { StoredDepth.value($0, near: 10) }
    #expect(near(values, [0.505, 0.909, 0.990], 5e-4))
    #expect(abs(StoredDepth.depth(0.5, near: 10) - 19.802) < 1e-3)
    for (near, bits, gap) in [(10.0, 24, 0.0015), (0.1, 24, 0.149), (10, 16, 0.378)] {
        #expect(abs(StoredDepth.gap(at: 500, near: near, bits: bits) - gap) < 0.02 * gap)
        // A slack twice as large as the step always separates the boards.
        #expect(StoredDepth.integer(500, near: near, bits: bits) != StoredDepth.integer(500 + 2 * gap, near: near, bits: bits))
    }
}

/// "The number changes every 0" doesn't exist: the smallest step, with the near plane at 50, is
/// four millionths.
@Test func theSmallestStepIsNeverWrittenAsZero() throws {
    for near in [0.1, 0.2, 0.5, 1, 2, 5, 10, 20, 50] {
        for depth in stride(from: 60.0, through: 900, by: 20) {
            for bits in [16, 24] {
                let gap = StoredDepth.gap(at: depth, near: near, bits: bits)
                let read = try #require(Double(StoredDepth.written(gap, .en).filter { $0 != "," }))
                #expect(abs(read - gap) <= max(0.05 * gap, 5e-5), "\(near), \(depth), \(bits): \(read) por \(gap)")
                #expect(read > 0)
            }
        }
    }
}

/// With x = 1 and y = z = 0 the three tips land in the same place: pulling right and down is pulling X.
@Test func theDragPicksTheArrowAmongTipsInOnePlace() {
    for (move, axis) in [(CGVector(dx: 17, dy: 10), 0), (CGVector(dx: -17, dy: -10), 0), (CGVector(dx: -17, dy: 10), 1), (CGVector(dx: 1, dy: -8), 2)] {
        #expect(IsoFigures.axis(among: [0, 1, 2], along: move) == axis, "\(move)")
    }
    #expect(IsoFigures.axis(among: [0, 1], along: CGVector(dx: 9, dy: 5)) == 0)
}
