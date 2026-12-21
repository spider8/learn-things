// The right, up and forward of a camera, from two angles in degrees.
function cameraBasis(azimuth: number, elevation: number): CameraBasis {
  return { right: [0, 0, 0], up: [0, 0, 0], forward: [0, 0, 0] };
}

// A point of the world seen from the camera: [x, y, depth].
function toCamera(point: Vec3, eye: Vec3, basis: CameraBasis): Vec3 {
  return [0, 0, 0];
}

// The point of the unit sphere at that longitude and latitude, in radians.
function sphere(longitude: number, latitude: number): Vec3 {
  return [0, 0, 0];
}
