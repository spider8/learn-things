/* O que vem pronto para as peças do curso de projeção: os tipos e a área de desenho. Roda antes
   de pieces.ts. Nada aqui é peça do aluno. */

/* Um par na tela e uma tripla no mundo. São listas comuns: p[0], p[1], p[2]. */
type Vec2 = number[];
type Vec3 = number[];

type Size = { width: number; height: number };

/* Os oito cantos de uma caixa e, para cada face, os índices dos cantos dela na ordem da borda. */
type Box = { vertices: Vec3[]; faces: number[][] };

/* Para onde a câmera aponta a direita, o alto e a frente dela, em coordenadas do mundo. */
type CameraBasis = { right: Vec3; up: Vec3; forward: Vec3 };

/* Onde o sinal está e qual ponta da rota ele alcançou por último: 0 é o começo, 1 é o fim. */
type Signal = { position: Vec3; lit: number };

/* A área de desenho do curso: o viewBox do SVG. */
const VIEW: Size = { width: 640, height: 400 };
