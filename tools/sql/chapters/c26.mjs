// Capítulo 26, views: a correção que aceita a barreira escrita de qualquer jeito, e quem empilha refreshes.
import { drawing } from './marks.mjs';

export const edits = [
  {
    find: `SELECT relname, reloptions FROM pg_class WHERE relname = 'v_equipe_tecnologia' ORDER BY 1;`,
    replace: `SELECT relname, (SELECT option_value::boolean FROM pg_options_to_table(reloptions)
                 WHERE option_name = 'security_barrier') AS barreira
FROM pg_class WHERE relname = 'v_equipe_tecnologia';`,
  },
  {
    find: `Um dashboard lê uma MV com <code>REFRESH … CONCURRENTLY</code> a cada 5 minutos. O refresh passou a levar 7 minutos. O que acontece?`,
    replace: `Um dashboard lê uma MV, e o cron do sistema dispara <code>REFRESH … CONCURRENTLY</code> a cada 5 minutos. O refresh passou a levar 7 minutos. O que acontece?`,
  },
  {
    find: `Leituras não são afetadas. Um agendador ingênuo empilha jobs; use`,
    replace: `Leituras não são afetadas. O cron do sistema empilha jobs, porque não sabe se o anterior terminou. Com o <code>pg_cron</code> a pilha não cresce: ele não abre a mesma tarefa duas vezes, e a segunda espera a primeira acabar. O atraso continua, porque cada rodada leva 7 minutos. Fora dele, use`,
  },
  {
    find: `<h3>Agregação: só filtros sob`,
    replace: `${drawing('view-pushdown', 'Até onde o filtro desce',
  'O filtro desce enquanto não muda a resposta. Tirar um cliente inteiro não muda a numeração dos outros; tirar datas muda.')}
<h3>Agregação: só filtros sob`,
  },
  {
    find: `Só a função do usuário ficou presa acima da barreira.</p>`,
    replace: `Só a função do usuário ficou presa acima da barreira.</p>
${drawing('barrier-leak', 'Quem vê a linha primeiro',
  'O planner põe o filtro mais barato na frente. Se o mais barato é o do atacante, ele vê as linhas antes de a view as esconder.')}`,
  },
  {
    find: `<div class="x-example" id="c26-x27"`,
    replace: `${drawing('refresh-modes', 'Trocar o arquivo ou remendá-lo',
  'O refresh comum grava um arquivo novo e fecha a porta enquanto isso. O concorrente compara, grava só a diferença e deixa ler.')}
<div class="x-example" id="c26-x27"`,
  },
  {
    find: `<div class="x-example" id="c26-x12"`,
    replace: `${drawing('check-option-ladder', 'Quem confere a linha gravada', '<code>LOCAL</code> confere só a peneira deste andar. <code>CASCADED</code> confere também as de baixo.')}
<div class="x-example" id="c26-x12"`,
  },
];
