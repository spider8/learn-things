/* A porta de entrada do desenho: o Swift manda o estado da cena e recebe as formas e as contas.
   Tudo o que o aluno escolheu chega aqui como números; nada do código dele toca a interface. */

type Scene = {
  /* A etapa do curso, de 1 a 13. O laboratório livre usa a 13. */
  step: number;
  /* O tamanho do painel onde o desenho aparece, em pontos da tela. */
  panel: Size;
  layers: Layers;
  plane: PlaneState;
  tilt: TiltState;
  volume: VolumeState;
  camera: CameraState;
  clip: ClipState;
  pick: Picked;
  /* O relógio da simulação, em segundos. */
  time: number;
  /* Com estágio acima de zero, o desenho é o do globo, e a cena da placa espera como está. */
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
