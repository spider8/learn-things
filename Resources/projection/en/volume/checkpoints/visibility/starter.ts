// How much of a lies along b.
function dot(a: Vec3, b: Vec3): number {
  return 0;
}

// A vector perpendicular to a and to b.
function cross(a: Vec3, b: Vec3): Vec3 {
  return [0, 0, 0];
}

// The normal of the face that goes through a, b and c, in that order.
function faceNormal(a: Vec3, b: Vec3, c: Vec3): Vec3 {
  return [0, 0, 0];
}

// Whether a face with that normal is turned toward the eye.
function isFacing(normal: Vec3, toEye: Vec3): boolean {
  return false;
}

// The indices of the depths, from the farthest to the nearest.
function paintOrder(depths: number[]): number[] {
  return [];
}
