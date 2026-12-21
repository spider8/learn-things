// The length of the route, measured in the world.
function pathLength(route: Vec3[]): number {
  return 0;
}

// The point at that distance from the start of the route.
function pointAt(route: Vec3[], distance: number): Vec3 {
  return [0, 0, 0];
}

// Where the signal is at that second, and which end it reached last.
function signal(route: Vec3[], speed: number, seconds: number): Signal {
  return { position: [0, 0, 0], lit: 0 };
}
