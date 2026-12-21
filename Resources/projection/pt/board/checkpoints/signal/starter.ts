// O comprimento da rota, medido no mundo.
function pathLength(route: Vec3[]): number {
  return 0;
}

// O ponto a essa distância do começo da rota.
function pointAt(route: Vec3[], distance: number): Vec3 {
  return [0, 0, 0];
}

// Onde o sinal está nesse segundo, e qual ponta ele alcançou por último.
function signal(route: Vec3[], speed: number, seconds: number): Signal {
  return { position: [0, 0, 0], lit: 0 };
}
