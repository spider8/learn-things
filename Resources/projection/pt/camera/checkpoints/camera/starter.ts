// A direita, o alto e a frente de uma câmera, a partir de dois ângulos em graus.
function cameraBasis(azimuth: number, elevation: number): CameraBasis {
  return { right: [0, 0, 0], up: [0, 0, 0], forward: [0, 0, 0] };
}

// Um ponto do mundo visto da câmera: [x, y, profundidade].
function toCamera(point: Vec3, eye: Vec3, basis: CameraBasis): Vec3 {
  return [0, 0, 0];
}

// O ponto da esfera de raio 1 nessa longitude e latitude, em radianos.
function sphere(longitude: number, latitude: number): Vec3 {
  return [0, 0, 0];
}
