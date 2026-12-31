import Foundation
import LearnCore
import Testing
@testable import ProjectionCore
@testable import ProjectionUI

/// What the figures of the light, camera, globe, perspective, clipping and matrix readings claim,
/// checked against the reference pieces and against the numbers the text cites.

private func near(_ a: [Double], _ b: [Double], _ slack: Double = 5e-4, _ location: SourceLocation = #_sourceLocation) {
    #expect(a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) <= slack }, "\(a), \(b)", sourceLocation: location)
}

@Test func turningTheLightChangesTheWallsAndNotTheTop() async throws {
    // Top, X wall and Y wall, with the light at elevation 50 and ambient 0.35.
    for (azimuth, tones) in [(0.0, [0.848, 0.350, 0.768]), (45, [0.848, 0.645, 0.645]), (90, [0.848, 0.768, 0.350])] {
        let lamp = OrbitView(azimuth: azimuth, elevation: 50)
        near([0, 2, 3].map { LitBox.tone($0, lamp, ambient: 0.35) }, tones)
        for face in LitBox.order {
            try await matches("shade(\(LitBox.normals[face]), \(LitBox.toLight(lamp)), 0.35)", [LitBox.tone(face, lamp, ambient: 0.35)])
        }
    }
    #expect(LitBox.normals.map(FigureMath.normalize) == [[0, 0, 1], [0, -1, 0], [1, 0, 0], [0, 1, 0], [-1, 0, 0]])
    // The bottom, which was left out of the table, doesn't show from any of the figure's views.
    for elevation in stride(from: 0.0, through: 90, by: 10) {
        #expect(OrbitLens(OrbitView(azimuth: 20, elevation: elevation), scale: 1, middle: .zero).facing([0, 0, -1]) <= 0)
    }
}

@Test func theOrbitingCameraMeasuresTheStepWithoutStretchingIt() async throws {
    let cases: [(OrbitView, eye: [Double], seen: [Double])] = [
        (OrbitView(azimuth: 0, elevation: 0), [0, 200, 0], [40, 30, 200]),
        (OrbitView(azimuth: 90, elevation: 0), [200, 0, 0], [0, 30, 160]),
        (OrbitView(azimuth: 0, elevation: 90), [0, 0, 200], [40, 0, 170]),
        (.isometric, [115.470, 115.470, 115.470], [28.284, 8.165, 159.585]),
        (OrbitView(azimuth: 30, elevation: 20), [93.969, 162.760, 68.404], [34.641, 21.350, 170.946]),
    ]
    for (view, eye, seen) in cases {
        let basis = FigureMath.cameraBasis(view.azimuth, view.elevation)
        near(OrbitRig.eye(basis), eye)
        near(OrbitRig.seen(basis), seen)
        try await matches("toCamera([40, 0, 30], \(OrbitRig.eye(basis)), cameraBasis(\(view.azimuth), \(view.elevation)))", OrbitRig.seen(basis))
        let step = FigureMath.subtract(OrbitRig.point, OrbitRig.eye(basis))
        #expect(abs(FigureMath.length(step) - FigureMath.length(OrbitRig.seen(basis))) < 1e-9)
        // The three products over the three arrows give back the point.
        let back = zip([basis.right, basis.up, basis.forward], OrbitRig.seen(basis)).reduce(OrbitRig.eye(basis)) { FigureMath.add($0, FigureMath.scale($1.0, $1.1)) }
        near(back, OrbitRig.point, 1e-9)
    }
    let study = FigureMath.cameraBasis(30, 20)
    #expect(abs(FigureMath.length(FigureMath.subtract(OrbitRig.point, OrbitRig.eye(study))) - 175.72) < 0.005)
}

/// The text's two turns, one at a time, arrive at the piece's three arrows; so does `lookAt`.
@Test func theBasisComesFromTwoTurnsOrFromTwoCrossProducts() async throws {
    for (azimuth, elevation) in [(0.0, 0.0), (45, FigureMath.isoElevation), (30, 20), (-135, 60)] {
        let basis = FigureMath.cameraBasis(azimuth, elevation)
        let e = FigureMath.direction(elevation)
        // Turning around is rotating about Z from Y toward X.
        for (tilted, arrow) in [([1.0, 0, 0], basis.right), ([0, -e[1], e[0]], basis.up), ([0, -e[0], -e[1]], basis.forward)] {
            near(FigureMath.turnZ(tilted, -azimuth), arrow, 1e-12)
        }
        let right = FigureMath.normalize(FigureMath.cross([0, 0, 1], basis.forward))
        near(right, basis.right, 1e-12)
        near(FigureMath.cross(basis.forward, right), basis.up, 1e-12)
    }
    #expect(FigureMath.length(FigureMath.cross([0, 0, 1], [0, 0, -1])) == 0)
}

@Test func theGlobeSceneIsTheLabsView() async throws {
    let cases: [(OrbitView, a: [Double], b: [Double])] = [
        (OrbitView(azimuth: 0, elevation: 0), [50, 0, 0.866], [50, 0, -0.866]),
        (OrbitView(azimuth: 180, elevation: 0), [-50, 0, -0.866], [-50, 0, 0.866]),
        (OrbitView(azimuth: 90, elevation: 0), [-86.603, 0, 0.5], [86.603, 0, 0.5]),
        (OrbitView(azimuth: 0, elevation: 90), [50, -86.603, 0], [50, 86.603, 0]),
    ]
    for (view, a, b) in cases {
        for ((longitude, latitude), expected) in zip(GlobeRig.places, [a, b]) {
            let seen = GlobeRig.seen(GlobeRig.world(longitude, latitude), view)
            near([seen.u, seen.v, seen.cosc], expected)
            try await matches("(() => { const g = globeView(\(view.azimuth), \(view.elevation), [0, 0], 100), p = sample(\(longitude), \(latitude)).p, s = onGlobe(g, p); return [s[0], -s[1], horizon(dot(p, g.toEye))]; })()",
                              [seen.u, seen.v, seen.cosc])
        }
    }
    // Off the view's equator the two come apart.
    let tilted = OrbitView(azimuth: 0, elevation: 20)
    let a = GlobeRig.seen(GlobeRig.world(30, 0), tilted), b = GlobeRig.seen(GlobeRig.world(150, 0), tilted)
    #expect(abs(a.u - b.u) < 1e-9 && abs(a.v - b.v) > 50)
}

@Test func gettingCloserChangesTheRatioAndNarrowingTheFieldDoesNot() async throws {
    let cases: [(TwoBoxes, front: Double, back: Double, ratio: Double)] = [
        (TwoBoxes(), 50, 25, 2), (TwoBoxes(advance: 200), 100, 33.333, 3), (TwoBoxes(focal: 400), 100, 50, 2),
        (TwoBoxes(advance: 200, focal: TwoBoxes.focal(holding: 200)), 50, 16.667, 3),
    ]
    for (boxes, front, back, ratio) in cases {
        near([boxes.width(0), boxes.width(1), boxes.ratio], [front, back, ratio])
        for (i, x) in [-110.0, 10].enumerated() {
            let depth = TwoBoxes.depths[i] - boxes.advance
            try await matches("projectPerspective([\(x + 100), 0, \(depth)], \(boxes.focal), [0, 0])[0] - projectPerspective([\(x), 0, \(depth)], \(boxes.focal), [0, 0])[0]", [boxes.width(i)])
        }
    }
    for advance in stride(from: 0.0, through: 250, by: 10) {
        #expect(abs(TwoBoxes(advance: advance, focal: TwoBoxes.focal(holding: advance)).width(0) - 50) < 1e-9)
    }
}

@Test func theMiddleOfTheEdgeIsNotTheMiddleOfTheScreen() async throws {
    let edge = ScreenEdge()
    near([0.25, 0.5, 0.75].map(edge.offset), [14.286, 60, 84.615])
    near([0.25, 0.5, 0.75].map { edge.point(edge.alongEdge($0))[1] }, [123.077, 160, 228.571])
    near([edge.alongEdge(0.5), edge.onScreen(0.5)], [0.2, 0.8], 1e-12)
    for far in stride(from: 100.0, through: 500, by: 50) {
        let edge = ScreenEdge(far: far)
        for along in [0.0, 0.2, 0.5, 0.95, 1] {
            let p = edge.point(along)
            try await matches("projectPerspective([\(p[0]), 0, \(p[1])], 200, [0, 0])[0]", [edge.offset(along)])
            // The fraction on screen, the way back, and 1/depth in a straight line between the two ends.
            let screen = edge.onScreen(along)
            near([edge.offset(along), edge.alongEdge(screen)], [-100 + 200 * screen, along], 1e-9)
            #expect(abs(1 / p[1] - (1 / edge.near + (1 / far - 1 / edge.near) * screen)) < 1e-12)
        }
    }
}

@Test func parallelEdgesMeetAtTheVanishingPointOfTheirDirection() async throws {
    let axes = [[1.0, 0, 0], [0, 1, 0], [0, 0, 1]]
    let cases: [(OrbitView, [[Double]?])] = [
        (OrbitView(azimuth: 30, elevation: 20), [[-48.6, 127.2], [442.9, 127.2], [320, 749.5]]),
        (OrbitView(azimuth: 0, elevation: 20), [nil, [320, 127.2], [320, 749.5]]),
        (.front, [nil, [320, 200], nil]),
        (.isometric, [[75.1, 58.6], [564.9, 58.6], [320, 482.8]]),
        (.above, [nil, nil, [320, 200]]),
    ]
    for (view, expected) in cases {
        let basis = FigureMath.cameraBasis(view.azimuth, view.elevation)
        for (way, goal) in zip(axes, expected) {
            let found = Vanishing.point(way, basis)
            #expect((found == nil) == (goal == nil), "\(view) \(way)")
            guard let found, let goal else { continue }
            near(found, goal, 0.05)
            // A point very far in this direction, starting from two different places, lands there.
            let ahead = FigureMath.dot(way, basis.forward) > 0 ? 1e9 : -1e9
            for start in [[0.0, 0, 0], [55, -60, 60]] {
                let far = Vanishing.seen(FigureMath.add(start, FigureMath.scale(way, ahead)), basis)
                near(FigureMath.projectPerspective(far, focal: Vanishing.focal, center: Vanishing.center), found, 1e-3)
            }
        }
    }
    let rails: [(Double, [Double])] = [(60, [186.7, 453.3, 400]), (240, [286.7, 353.3, 250]), (960, [311.7, 328.3, 212.5]), (4800, [318.3, 321.7, 202.5])]
    for (depth, spots) in rails {
        let now = Vanishing.rails(depth)
        near([now[0][0], now[1][0], now[0][1]], spots, 0.05)
        try await matches("projectPerspective([40, -60, \(depth)], 200, [320, 200])", now[1])
    }
    // With the box anywhere on the control, all of its corners stay in front of the eye.
    for azimuth in stride(from: -180.0, through: 180, by: 15) {
        for elevation in [0.0, 20, 35, 60, 90] {
            for shift in [-60.0, 0, 60] {
                let depths = Vanishing.box(shift: shift).map { Vanishing.seen($0, FigureMath.cameraBasis(azimuth, elevation))[2] }
                #expect(depths.min()! > 40)
            }
        }
    }
}

/// The numbers from the readings that have no figure: the horizontal field, the angle at the edge
/// and the eye per face.
@Test func theFieldAndTheEyePerFaceAreWhatTheReadingSays() async throws {
    try await matches("[60, 90].map((v) => 2 * Math.atan(320 / focalLength(400, radians(v))) * 180 / Math.PI)", [60.0, 90].map {
        2 * atan(320 / FigureMath.focalLength(height: 400, field: FigureMath.radians($0))) * 180 / .pi
    })
    near([60.0, 90].map { 2 * atan(320 / FigureMath.focalLength(height: 400, field: FigureMath.radians($0))) * 180 / .pi }, [85.5, 116], 0.05)
    let slice = { (from: Double, to: Double) in 200 * (tan(FigureMath.radians(to)) - tan(FigureMath.radians(from))) }
    near([slice(-5, 5), slice(40, 50)], [35, 70.5], 0.05)
    try await matches("[[3, 1, 2], [1, 1, 20]].map((eye) => dot([15, 0, 0], subtract(eye, [2, 0, 0])))", [15, -15])
    try await matches("[[3, 1, 2], [1, 1, 20]].map((eye) => dot([15, 0, 0], subtract(eye, [2, 3, 5])))", [15, -15])
}

@Test func theClippedEdgeRunsOutwardAndTheUnclippedOneInward() async throws {
    near(CutEdge.onScreen(CutEdge.b), [120, -60])
    near(CutEdge.onScreen(CutEdge.a), [0, 0])
    for (depth, end) in [(0.5, [240.0, -120]), (1, [160, -80]), (1.6, [130, -65])] {
        near(CutEdge.onScreen(CutEdge.cut(depth)), end)
        try await matches("(() => { const [p] = clipSegment([0, 0, -1], [6, 3, 2], \(depth)); return [...p, ...projectPerspective(p, 40, [0, 0])]; })()", CutEdge.cut(depth) + end)
    }
}

@Test func theFaceLosesAndGainsCornersOneEdgeAtATime() async throws {
    let walk = ClipWalk(triangle: ClipCase.one.triangle)
    #expect((1...3).map(walk.output) == [[[0, 0, 3]], [[0, 0, 3], [4, 0, 3], [3, 0, 1]], [[0, 0, 3], [4, 0, 3], [3, 0, 1], [1, 0, 1]]])
    // Including with a corner right on the plane, which is where dragging tends to stop.
    let dragged = [[[-1.5, 0, 1.0], [4, 0, 3], [2, 0, -1]], [[0.25, 0, -1.25], [6, 0, 1], [2, 0, 2.75]]]
    for triangle in ClipCase.allCases.map(\.triangle) + dragged {
        let output = ClipWalk(triangle: triangle).output(3)
        #expect(output == FigureMath.clipPolygon(triangle, near: 1))
        try await matches("clipPolygon(\(triangle), 1)", output.flatMap { $0 })
    }
}

@Test func aChangeOnlyMovesTheSpacesAfterIt() async throws {
    let cases: [(SpaceChain.Change, [[Double]], first: Int)] = [
        (.none, [[20, 0, 10], [30, 20, 10], [30, 10, 100], [380, 180], [560, 180]], 5),
        (.part, [[20, 0, 10], [50, 20, 10], [50, 10, 100], [420, 180], [600, 180]], 1),
        (.camera, [[20, 0, 10], [30, 20, 10], [30, 10, 200], [350, 190], [530, 190]], 2),
        (.window, [[20, 0, 10], [30, 20, 10], [30, 10, 100], [380, 180], [380, 180]], 4),
    ]
    for (change, values, first) in cases {
        let chain = SpaceChain(change: change)
        zip(chain.values, values).forEach { near($0, $1, 1e-9) }
        #expect(chain.firstChanged == first)
        try await matches("""
            (() => {
              const seen = toCamera(\(chain.values[1]), \(chain.eye), cameraBasis(0, 0));
              const screen = projectPerspective(seen, 200, [320, 200]);
              const fit = Math.min(\(chain.panel.width) / 640, \(chain.panel.height) / 400);
              return [...seen, ...screen, (\(chain.panel.width) - 640 * fit) / 2 + screen[0] * fit];
            })()
            """, chain.values[2] + chain.values[3] + [chain.values[4][0]])
    }
}

@Test func theSixPlanesKeepWhatTheCameraSees() async throws {
    let frustum = Frustum()
    near([frustum.tall * 100, frustum.wide * 100], [57.7, 92.4], 0.05)
    near(frustum.rim(40)[2] + frustum.rim(160)[2], [37, 23.1, 40, 147.8, 92.4, 160], 0.05)
    #expect(frustum.contains([0, 0, 100]))
    #expect(!frustum.contains([100, 0, 100]) && !frustum.contains([0, 0, 20]) && !frustum.contains([0, 0, 161]))
    #expect(frustum.cuts(Frustum.box(side: 0, depth: 110)) == [0, 0, 0, 0, 0, 0])
    #expect(frustum.cuts(Frustum.box(side: 0, depth: 155)) == [0, 4, 0, 0, 0, 0])
    #expect(frustum.cuts(Frustum.box(side: 0, depth: 45)) == [4, 0, 0, 0, 0, 0])
    #expect(frustum.cuts(Frustum.box(side: 100, depth: 110))[3] > 0)
    // Fully covered, the aperture cuts the box without cutting any edge.
    let close = Frustum(near: 10), wrapped = Frustum.box(side: 0, depth: 10)
    #expect(close.crosses(wrapped, at: 10) && close.cuts(wrapped)[0] == 0)
    #expect(!frustum.crosses(Frustum.box(side: 100, depth: 45), at: 40))

    for (side, depth) in [(0.0, 45.0), (0, 110), (0, 155), (100, 110), (0, 0), (100, 45), (0, 220)] {
        let box = Frustum.box(side: side, depth: depth)
        for face in FigureMath.boxFaces {
            let ring = face.map { box[$0] }, kept = frustum.clip(ring)
            #expect(kept.allSatisfy { frustum.inside($0).allSatisfy { $0 > -1e-9 } })
            // With only the near plane, the math is the piece's.
            let open = Frustum(field: 179, near: frustum.near, far: 1e6)
            near(open.clip(ring).flatMap { $0 }, FigureMath.clipPolygon(ring, near: frustum.near).flatMap { $0 }, 1e-9)
        }
        // Every point of an edge is inside if, and only if, it falls in its solid stretch.
        for edge in Frustum.edges {
            let a = box[edge[0]], b = box[edge[1]], span = frustum.span(a, b)
            for t in stride(from: 0.005, through: 1, by: 0.03) {
                let within = span.map { t >= $0.from && t <= $0.to } ?? false
                #expect(frustum.contains(FigureMath.lerp(a, b, t)) == within, "\(side) \(depth) \(edge) \(t)")
            }
        }
    }
    // The piece's 640 × 400 screen and the four sides of the frustum are the same border.
    try await matches("projectPerspective([\(frustum.wide * 100), \(frustum.tall * 100), 100], focalLength(400, radians(60)), [320, 200])", [640, 0])
}

@Test func onlyTheSignalMeasuredInTheWorldKeepsItsTime() async throws {
    let cases: [(OrbitView, [Double], corner: Double)] = [
        (.isometric, [24.495, 32.660], 3), (OrbitView(azimuth: 0, elevation: 10), [30, 6.946], 5.684),
        (OrbitView(azimuth: 90, elevation: 10), [5.209, 40], 0.807), (.above, [30, 40], 3),
    ]
    for (view, lengths, corner) in cases {
        let race = RouteRace(view: view)
        near(race.screen + [race.corner], lengths + [corner])
        near(race.inImage(race.corner), [30, 0, 0], 1e-9)
        near(race.inImage(RouteRace.duration), [30, 40, 0], 1e-9)
        for p in RouteRace.route {
            try await matches("projectOrtho(toCamera(\(p), [0, 0, 0], cameraBasis(\(view.azimuth), \(view.elevation))), 1, [0, 0])", [race.onScreen(p)[0], -race.onScreen(p)[1]])
        }
        // Equal time steps are equal steps in the image, until the corner arrives.
        let steps = [0.2, 0.4, 0.6].map { race.onScreen(race.inImage($0)) }
        #expect(abs(hypot(steps[1][0] - steps[0][0], steps[1][1] - steps[0][1]) - hypot(steps[2][0] - steps[1][0], steps[2][1] - steps[1][1])) < 1e-9)
    }
    for time in [0.0, 1.5, 2.5, 3, 3.5, 7] {
        try await matches("signal(\(RouteRace.route), 10, \(time)).position", RouteRace.inWorld(time))
    }
    // Seen end-on, a stretch vanishes from the image, and the signal crosses it all at once.
    let flat = RouteRace(view: .front)
    near(flat.screen + [flat.corner], [30, 0, 7], 1e-9)
    #expect(flat.inImage(7).allSatisfy { $0.isFinite })
}

@Test func theFourthColumnMovesPointsAndLeavesVectorsAlone() {
    let point = [10.0, 0, 0, 1], vector = [10.0, 0, 0, 0]
    let turnThenMove = MatrixChain(), moveThenTurn = MatrixChain(order: [.shift, .turn, .grow])
    for (row, goal) in zip(turnThenMove.matrix.rows, [[0.0, -1, 0, 100], [1, 0, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]]) { near(row, goal, 1e-9) }
    near(turnThenMove.matrix.apply(point), [100, 10, 0, 1], 1e-9)
    near(moveThenTurn.matrix.apply(point), [0, 110, 0, 1], 1e-9)
    near(moveThenTurn.matrix.column(3), [0, 100, 0, 1], 1e-9)
    for chain in [turnThenMove, moveThenTurn] { near(chain.matrix.apply(vector), [0, 10, 0, 0], 1e-9) }
    near(Matrix4.move([100, 0, 0]).apply(point), [110, 0, 0, 1])
    #expect(MatrixChain(on: []).matrix == .identity)

    // The single table gives the same as one operation at a time, in every order and combination.
    let orders: [[MatrixChain.Move]] = [[.turn, .shift, .grow], [.turn, .grow, .shift], [.shift, .turn, .grow], [.shift, .grow, .turn], [.grow, .turn, .shift], [.grow, .shift, .turn]]
    let choices: [Set<MatrixChain.Move>] = [[.turn], [.shift], [.grow], [.turn, .shift], [.turn, .grow], [.shift, .grow], [.turn, .shift, .grow]]
    for order in orders {
        for on in choices {
            let chain = MatrixChain(order: order, on: on)
            let slow = chain.active.reduce([10.0, 20, 5]) { p, move in
                switch move {
                case .turn: FigureMath.turnZ(p, 90)
                case .shift: FigureMath.add(p, [100, 0, 0])
                case .grow: FigureMath.scale(p, 2)
                }
            }
            near(chain.matrix.apply([10, 20, 5, 1]), slow + [1], 1e-9)
        }
    }
}

@Test func theTableAndTheDivisionGiveWhatThePerspectivePieceGives() async throws {
    for (row, goal) in zip(ClipSpace.matrix.rows, [[0.625, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1.0101, -10.101], [0, 0, 1, 0]]) { near(row, goal, 5e-5) }
    let start = ClipSpace()
    near(start.clip, [50, 20, 90.909, 100])
    near(start.divided + start.screen, [0.5, 0.2, 0.909, 480, 160])
    near(ClipSpace(point: [0, 0, 10]).divided + ClipSpace(point: [0, 0, 1000]).divided, [0, 0, 0, 0, 0, 1], 1e-9)
    let behind = ClipSpace(point: [10, 0, -1])
    near(behind.clip, [6.25, 0, -11.111, -1])
    #expect(behind.fate == .behind && abs(behind.screen[0] + 1680) < 1e-9)
    #expect([[80.0, 20, 300], [150, 20, 60], [80, 20, -20], [0, 0, 5]].map { ClipSpace(point: $0).fate } == [.inside, .aside, .behind, .tooNear])

    let frustum = Frustum(field: 90, near: 10, far: 1000)
    for x in stride(from: -210.0, through: 210, by: 30) {
        for z in [-40.0, 5, 10, 60, 100, 250, 400] {
            let space = ClipSpace(point: [x, 20, z])
            try await matches("projectPerspective([\(x), 20, \(z)], 200, [320, 200])", space.screen)
            // A comparison with w says the same as the six planes. With f = 200 the field is 90°.
            #expect((space.fate == .inside) == frustum.contains([x, 20, z]), "\(x) \(z)")
        }
    }
    // The stored number is the one in the z-buffer reading.
    for (z, stored) in [(20.0, 0.505), (100, 0.909), (500, 0.990)] {
        near([ClipSpace(point: [0, 0, z]).divided[2], (1 / 10 - 1 / z) / (1 / 10 - 1 / 1000)], [stored, stored])
    }
}

/// The note about the order of the turns, at every point of both controls: "makes no difference"
/// only when the two cameras are equal, and "por baixo" only when the second looks from below the
/// floor with a level horizon.
@Test func theOrderNoteIsTrueAtEveryAngle() {
    for azimuth in stride(from: -180.0, through: 180, by: 5) {
        for elevation in stride(from: 0.0, through: 90, by: 5) {
            let right = FigureMath.cameraBasis(azimuth, elevation), swapped = FigureMath.swappedBasis(azimuth, elevation), why = "\(azimuth), \(elevation)"
            let isSame = zip(right.right + right.up + right.forward, swapped.right + swapped.up + swapped.forward).allSatisfy { abs($0 - $1) < 1e-9 }
            switch RotationOrder(OrbitView(azimuth: azimuth, elevation: elevation)) {
            case .same: #expect(isSame && (azimuth == 0 || elevation == 0), "\(why)")
            case .below: #expect(!isSame && abs(azimuth) == 180 && swapped.forward[2] > 0 && abs(swapped.right[2]) < 1e-9, "\(why)")
            case .leaning(let tilt): #expect(!isSame && tilt > 0.05 && abs(swapped.right[2]) > 1e-9, "\(why)")
            }
            // The drawn line: from below and straight up, it came out at 45° with "level horizon"
            // written under it.
            let isLeaning = if case .leaning = RotationOrder(OrbitView(azimuth: azimuth, elevation: elevation)) { true } else { false }
            #expect((abs(FigureMath.horizonSlope(swapped)) > 1e-3) == isLeaning, "\(why)")
        }
    }
}

/// The whole piece in the drawing, in every order, combination and view, and still big enough to read.
@Test func thePartOfTheChainNeverLeavesTheDrawing() {
    let moves = MatrixChain.Move.allCases, middle = CGPoint(x: MatrixChain.size.width / 2, y: MatrixChain.size.height / 2)
    let orders = moves.flatMap { a in moves.filter { $0 != a }.flatMap { b in moves.filter { $0 != a && $0 != b }.map { [a, b, $0] } } }
    let choices: [Set<MatrixChain.Move>] = [[], [.turn], [.shift], [.grow], [.turn, .shift], [.turn, .grow], [.shift, .grow], Set(moves)]
    let canvas = CGRect(origin: .zero, size: MatrixChain.size).insetBy(dx: 17.9, dy: 17.9)
    for order in orders {
        for on in choices {
            let chain = MatrixChain(order: order, on: on)
            for azimuth in stride(from: -180.0, through: 180, by: 15) {
                for elevation in stride(from: 0.0, through: 90, by: 15) {
                    let lens = MatrixChain.lens(chain.matrix, far: chain.goesFar ? 1 : 0, basis: FigureMath.cameraBasis(azimuth, elevation), middle: middle)
                    #expect(MatrixChain.corners(chain.matrix).allSatisfy { canvas.contains(lens.point($0)) }, "\(order), \(on), \(azimuth), \(elevation)")
                    #expect(lens.scale > 0.5, "\(order), \(on), \(azimuth), \(elevation): \(lens.scale)")
                }
            }
        }
    }
}

/// Both globe figures name the same side for the same place, at every stop of the controls.
@Test func bothGlobesNameTheSameSide() {
    for center in stride(from: -180.0, through: 180, by: 5) {
        for (longitude, latitude) in GlobeRig.places.map({ ($0.longitude, $0.latitude) }) where latitude == 0 {
            let flat = FigureMath.equator(longitude, center: center).cosc, orbit = GlobeRig.seen(GlobeRig.world(longitude, 0), OrbitView(azimuth: center, elevation: 0)).cosc
            for language in AppLanguage.allCases { #expect(GlobeRig.side(flat, language) == GlobeRig.side(orbit, language), "\(longitude) de \(center)") }
        }
    }
}
