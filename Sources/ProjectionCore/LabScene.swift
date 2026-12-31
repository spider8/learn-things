import Foundation

/// What the learner chose in a lab scene: only numbers and keys. The engine receives this as JSON
/// and returns the drawing; the field names are those of `scene.ts`.
package struct LabScene: Codable, Equatable, Sendable {
    /// The course stage, from 1 to 13.
    package var step = 1
    package var panel = PanelSize()
    package var layers = Layers()
    package var plane = Plane()
    package var tilt = Tilt()
    package var volume = Volume()
    package var camera = Camera()
    package var clip = Clip()
    package var pick = Pick()
    /// The simulation clock, in seconds.
    package var time = 0.0
    package var globe = Globe()

    package init() {}

    package struct PanelSize: Codable, Equatable, Sendable {
        package var width = 640.0
        package var height = 400.0
        package init() {}
        package init(width: Double, height: Double) {
            self.width = width
            self.height = height
        }
    }

    package struct Layers: Codable, Equatable, Sendable {
        package init() {}
        package var grid = true
        package var axes = false
        package var vertices = true
        package var normals = false
        package var faces = true
        package var outlines = true
        package var light = true
        package var labels = true
    }

    package struct Plane: Codable, Equatable, Sendable {
        package init() {}
        /// Empty until the learner marks the point.
        package var a: [Double] = []
        package var b: [Double] = []
        /// How much of the path from A to B shows: 1 the horizontal step, 2 the vertical, 3 the segment.
        package var legs = 1
        package var t = 0.0
    }

    package struct Tilt: Codable, Equatable, Sendable {
        package init() {}
        package var angle = 0.0
        package var x = 40.0
        package var y = 40.0
        package var z = 0.0
        package var showX = true
        package var showY = false
        package var showZ = true
        /// 0 is the plan view, 1 is the isometric.
        package var blend = 1.0
        package var center = 0.0
        /// Starts zoomed in: at scale 1 the 40-unit arrows vanish in the panel.
        package var scale = 2.5
        package var shift = 0.0
        /// How many corners of the square have been projected; 5 closes the outline.
        package var corners = 1
        package var swap = false
    }

    package struct Volume: Codable, Equatable, Sendable {
        package init() {}
        package var height = 0.0
        package var cull = false
        package var reverse = false
        package var pair = false
        package var split = false
        package var filled = false
        /// 0 wireframe, 1 a single color, 2 three fixed tones, 3 computed light.
        package var style = 0
        package var lightAngle = 20.0
        package var ambient = 0.35
        package var turn = 0.0
    }

    package struct Camera: Codable, Equatable, Sendable {
        package init() {}
        package var azimuth = LabScene.isoAzimuth
        package var elevation = LabScene.isoElevation
        package var target = [0.0, 0.0]
        package var pan = 0.0
        package var zoom = 1.4
        package var perspective = false
        /// The vertical field of view, in degrees.
        package var fov = 40.0
        package var distance = 440.0

        /// Everything back to the isometric view, in whichever projection is chosen.
        package mutating func reset() {
            let perspective = perspective
            self = Camera()
            self.perspective = perspective
        }
    }

    package struct Clip: Codable, Equatable, Sendable {
        package init() {}
        package var depth = 2.2
        package var enabled = false
    }

    package struct Pick: Codable, Equatable, Sendable {
        package init() {}
        package var part = 0
        package var vertex = 6
        package var face = -1
    }

    package struct Globe: Codable, Equatable, Sendable {
        package init() {}
        /// 0 outside the globe; 1 to 4, the stages of the experiment.
        package var stage = 0
        package var longitude = 0.0
        package var latitude = 0.0
        package var zoom = 1.0
        package var hide = false
        package var parallels = false
        package var meridians = false
        package var cloud = false
        package var profile = false
        package var t = 0.0
        package var site = 0
        /// Longitude and latitude of the free point P, in degrees.
        package var place = [-46.6, -23.5]
    }

    package static let isoAzimuth = 45.0
    /// The elevation at which the three axes shrink equally: asin(1/√3), about 35.264°.
    package static let isoElevation = asin(1 / 3.0.squareRoot()) * 180 / .pi
    /// The signal's round trip along the 137-unit route at 32 per second.
    package static let signalPeriod = 2 * 137.0 / 32

    /// The free lab scene: the finished board, with everything turned on.
    package static var board: LabScene {
        var scene = LabScene()
        scene.step = 13
        scene.volume.cull = true
        scene.volume.filled = true
        scene.volume.style = 3
        scene.volume.height = 70
        scene.pick.part = 1
        scene.layers.vertices = false
        return scene
    }

    /// Entering a stage turns on what the earlier ones left ready. From the camera on, the box is
    /// already painted with light and without back faces, even if the learner jumped straight
    /// there.
    package mutating func enter(_ next: Int) {
        step = min(13, max(1, next))
        globe.stage = 0
        if step < 11 { camera.perspective = false }
        if step == 11 { camera.distance = max(200, camera.distance) }
        if step >= 9 { volume.cull = true }
        if step >= 10 { volume.style = 3 }
        if step == 13, pick.part == 0 { pick.part = 1 }
        if step != 13, step != 8, step != 11 { pick.part = 0 }
        if step == 8 || step == 11 { pick.part = min(pick.part, 1) }
    }

    /// A saved state only comes back if each number is where the controls would leave it: the
    /// progress file may have been edited by hand or come from another version.
    package var isValid: Bool {
        func within(_ value: Double, _ range: ClosedRange<Double>) -> Bool { value.isFinite && range.contains(value) }
        func point(_ p: [Double], _ range: ClosedRange<Double>) -> Bool { p.count == 2 && p.allSatisfy { within($0, range) } }
        return (1...13).contains(step)
            && within(panel.width, 1...20_000) && within(panel.height, 1...20_000)
            && (plane.a.isEmpty || point(plane.a, -10...650)) && (plane.b.isEmpty || point(plane.b, -10...650))
            && (1...3).contains(plane.legs) && within(plane.t, 0...1)
            && within(tilt.angle, 0...60) && [tilt.x, tilt.y, tilt.z, tilt.center].allSatisfy { within($0, -100...100) }
            && within(tilt.blend, 0...1) && within(tilt.scale, 0.25...6) && within(tilt.shift, -300...300) && (0...5).contains(tilt.corners)
            && within(volume.height, 0...120) && (0...3).contains(volume.style) && within(volume.lightAngle, -360...360)
            && within(volume.ambient, 0...1) && within(volume.turn, -360...360)
            && within(camera.azimuth, -360...360) && within(camera.elevation, 0...90) && point(camera.target, -200...200)
            && within(camera.pan, -200...200) && within(camera.zoom, 0.3...5) && within(camera.fov, 10...120)
            && within(camera.distance, 40...1500)
            && within(clip.depth, -3...5)
            && (0...40).contains(pick.part) && (-1...7).contains(pick.vertex) && (-1...5).contains(pick.face)
            && within(time, 0...100_000)
            && (globe.stage == 0 || step == 10) && (0...4).contains(globe.stage) && within(globe.longitude, -360...360) && within(globe.latitude, -90...90)
            && within(globe.zoom, 0.3...5) && within(globe.t, 0...1) && (0...2).contains(globe.site)
            && globe.place.count == 2 && within(globe.place[0], -180...180) && within(globe.place[1], -90...90)
    }
}
