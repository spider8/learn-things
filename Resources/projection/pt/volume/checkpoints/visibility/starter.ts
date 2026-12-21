// Quanto de a está na direção de b.
function dot(a: Vec3, b: Vec3): number {
  return 0;
}

// Um vetor perpendicular a a e a b.
function cross(a: Vec3, b: Vec3): Vec3 {
  return [0, 0, 0];
}

// A normal da face que passa por a, b e c, nessa ordem.
function faceNormal(a: Vec3, b: Vec3, c: Vec3): Vec3 {
  return [0, 0, 0];
}

// Se uma face com essa normal está virada para o olho.
function isFacing(normal: Vec3, toEye: Vec3): boolean {
  return false;
}

// Os índices das profundidades, da mais distante à mais próxima.
function paintOrder(depths: number[]): number[] {
  return [];
}
