// The same direction with length 1.
function normalize(v: Vec3): Vec3 {
  return [0, 0, 0];
}

// The brightness of a face, from ambient up to 1.
function shade(normal: Vec3, toLight: Vec3, ambient: number): number {
  return 0;
}
