// A mesma direção com comprimento 1.
function normalize(v: Vec3): Vec3 {
  return [0, 0, 0];
}

// O brilho de uma face, de ambient até 1.
function shade(normal: Vec3, toLight: Vec3, ambient: number): number {
  return 0;
}
