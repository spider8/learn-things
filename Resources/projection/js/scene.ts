/* The drawing's front door: Swift sends the scene state and receives the shapes and the math.
   Everything the learner chose arrives here as numbers; none of their code touches the interface. */

type Scene = {
  /* The course step, from 1 to 13. The free lab uses 13. */
  step: number;
  /* The size of the panel where the drawing appears, in screen points. */
  panel: Size;
  layers: Layers;
  plane: PlaneState;
  tilt: TiltState;
  volume: VolumeState;
  camera: CameraState;
  clip: ClipState;
  pick: Picked;
  /* The simulation clock, in seconds. */
  time: number;
  /* With a stage above zero, the drawing is the globe's, and the board scene waits as it is. */
  globe: GlobeState;
};

function draw(scene: Scene, pt: boolean, dark: boolean): Frame {
  const sketch = new Sketch(pt, dark);
  if (scene.globe.stage > 0) {
    drawGlobe(sketch, scene.globe);
    return sketch.frame();
  }
  switch (scene.step) {
    case 1: drawPlane(sketch, scene.plane, scene.panel, scene.layers.grid); break;
    case 2: drawLine(sketch, scene.plane, false, scene.layers.grid); break;
    case 3: drawLine(sketch, scene.plane, true, scene.layers.grid); break;
    case 4: drawAxes(sketch, scene.tilt); break;
    case 5: drawIso(sketch, scene.tilt, scene.layers.grid); break;
    case 6: drawDiamond(sketch, scene.tilt, scene.layers.grid); break;
    case 12: drawClip(sketch, scene.clip); break;
    default: drawSolid(sketch, scene);
  }
  return sketch.frame();
}
