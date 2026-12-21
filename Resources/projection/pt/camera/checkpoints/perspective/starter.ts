// A distância do olho ao plano de imagem. fovY está em radianos.
function focalLength(viewportHeight: number, fovY: number): number {
  return 0;
}

// Um ponto da câmera [x, y, profundidade] na tela, sem perspectiva.
function projectOrtho(p: Vec3, scale: number, center: Vec2): Vec2 {
  return [0, 0];
}

// O mesmo ponto com perspectiva.
function projectPerspective(p: Vec3, focal: number, center: Vec2): Vec2 {
  return [0, 0];
}
