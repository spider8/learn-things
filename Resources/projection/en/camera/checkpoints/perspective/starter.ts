// The distance from the eye to the image plane. fovY is in radians.
function focalLength(viewportHeight: number, fovY: number): number {
  return 0;
}

// A camera point [x, y, depth] on screen, without perspective.
function projectOrtho(p: Vec3, scale: number, center: Vec2): Vec2 {
  return [0, 0];
}

// The same point with perspective.
function projectPerspective(p: Vec3, focal: number, center: Vec2): Vec2 {
  return [0, 0];
}
