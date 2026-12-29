import { drawing, svgFigure } from './marks.mjs';

export const edits = [
  // c13-5: quem esconde o fan-out é o DISTINCT, não as duplicatas
  {
    find: `(que escondem justamente o fan-out)`,
    replace: `(que esconde justamente o fan-out)`,
  },

  // c13-6: o que a função na coluna obriga a fazer
  {
    find: `<p>A versão com cast lê tudo; a versão com faixa usa o índice de <code>criado_em</code>. E aqui o índice de expressão nem é opção:</p>`,
    replace: `${drawing('sargable-range', 'A função na coluna e o intervalo', 'O índice guarda a coluna, não a função dela. Com a função, é preciso calcular linha por linha; com o intervalo, bastam as duas pontas.')}

<p>A versão com cast lê tudo; a versão com faixa usa o índice de <code>criado_em</code>. Um índice serve quando a pergunta vira um trecho contínuo da ordem dele. Quando não vira, há dois caminhos: mudar a pergunta, como na faixa, ou criar um índice na ordem da pergunta, como em <code>lower(email)</code>. Com a data, o segundo caminho nem existe:</p>`,
  },

  // c13-3 e c13-4: o fuso e o NOT IN já foram contados nos capítulos 1 e 2; aqui fica o que é daqui
  {
    find: `<p><code>timestamp</code> (sem fuso) guarda uma data e uma hora de relógio de parede, sem dizer de onde. <code>timestamptz</code> guarda um <strong>instante</strong> (internamente em UTC) e o apresenta no fuso da sessão. A tabela <code>eventos_utc</code>`,
    replace: `<p>Um <code>timestamp</code> sem fuso é uma hora de relógio de parede, sem dizer de onde (<a href="#c02-4">capítulo 2</a>). A tabela <code>eventos_utc</code>`,
  },
  {
    find: `<p>Zero. Não porque todo cliente indicou alguém, mas porque a subconsulta contém <code>NULL</code>. <code>x NOT IN (a, b, NULL)</code> é <code>x &lt;&gt; a AND x &lt;&gt; b AND x &lt;&gt; NULL</code>, e <code>x &lt;&gt; NULL</code> é <code>NULL</code>: a conjunção nunca é verdadeira. Um único NULL na lista transforma o <code>NOT IN</code> em “nenhuma linha”, e isso pode acontecer em produção no dia em que alguém grava o primeiro NULL na coluna. <code>NOT EXISTS</code> não tem esse problema, e o PostgreSQL o executa como anti-join (o <code>NOT IN</code>`,
    replace: `<p>Zero, porque a subconsulta contém <code>NULL</code>, e um só basta para nenhuma linha passar (o motivo está no <a href="#c01-8">capítulo 1</a>). Em produção, o relatório fica vazio no dia em que alguém grava o primeiro NULL na coluna. <code>NOT EXISTS</code> não tem esse problema, e o PostgreSQL o executa como anti-join (o <code>NOT IN</code>`,
  },

  // c13-5: a ponta do BETWEEN
  {
    find: `<p>O pedido feito no dia 31 de manhã some do relatório de março. As “correções” comuns pioram: <code>BETWEEN '2025-03-01' AND '2025-04-01'</code> inclui pedidos feitos exatamente à meia-noite de 1º de abril, que também entram no relatório de abril (contados duas vezes); <code>BETWEEN '2025-03-01' AND '2025-03-31 23:59:59'</code> perde o último segundo, já que <code>timestamptz</code> tem precisão de microssegundo. O intervalo semiaberto`,
    replace: `<p>O pedido 209, feito no dia 31 às 11:13, some do relatório de março. As “correções” comuns trocam o erro de lugar: uma perde o último segundo do mês, a outra conta duas vezes a meia-noite.</p>

${drawing('between-half-open', 'Em que mês cai cada pedido', 'O fim de março, escrito de quatro formas, e o relatório de abril, que começa à meia-noite do dia 1º. Os dois pedidos sem número são imaginados, para testar a virada.')}

<p>O intervalo semiaberto`,
  },

  // c13-6: o sorteio, e os trigramas que o padrão não pede
  {
    find: `Repare nos <code>Buffers</code> do <code>EXPLAIN</code>: o <code>SYSTEM</code> lê pouquíssimas páginas. Para “5 linhas aleatórias”`,
    replace: `Repare nos <code>Buffers</code> do <code>EXPLAIN</code>: o <code>SYSTEM</code> lê oito páginas.</p>

${drawing('tablesample-pages', 'As 1.154 páginas de acessos e o sorteio', 'Troque a semente algumas vezes em cada método e compare a estimativa de erros com a da tabela. O sorteio é o do PostgreSQL; a rajada, em 24 páginas vizinhas, é imaginada.')}

<p>Para “5 linhas aleatórias”`,
  },
  {
    find: `<p>Agora o plano é um <code>Bitmap Index Scan</code> no índice de trigramas. O mesmo índice`,
    replace: `<p>Agora o plano é um <code>Bitmap Index Scan</code> no índice de trigramas. Os trigramas com espaço são de começo e fim de palavra; do lado em que o <code>%</code> encosta na palavra, o banco não pede o seu (aqui, o de <code>17</code> com um espaço depois), porque <code>/produtos/170</code> também serviria. O mesmo índice`,
  },
  {
    find: `se a collation da coluna for <code>C</code> (como neste banco). Com collations linguísticas`,
    replace: `se a collation da coluna compara por bytes (como a <code>C.UTF-8</code> deste banco). Com collations linguísticas`,
  },

  // c13-7: a injeção muda a árvore, o parâmetro não
  {
    find: `<p>O termo <code>x' OR '1'='1</code> fecha a aspa, acrescenta uma condição sempre verdadeira e reabre a aspa que a função fecha: a consulta executada é <code>WHERE nome = 'x' OR '1'='1'</code>, e todos os clientes voltam. Nesta função`,
    replace: `<p>O termo <code>x' OR '1'='1</code> fecha a aspa, acrescenta uma condição sempre verdadeira e reabre a aspa que a função fecha: a consulta executada é <code>WHERE nome = 'x' OR '1'='1'</code>, e todos os clientes voltam.</p>

${drawing('injection-parse', 'O mesmo termo, colado no texto ou mandado à parte', 'Escreva o que quiser no lugar do nome. Em laranja, o que veio de fora: colado, ele passa pelo parser; como parâmetro, não.')}

<p>Nesta função`,
  },

  // c13-3: o exemplo do arredondamento mostrava o mesmo número dos dois lados
  {
    find: `15 dígitos significativos (0.1 vira 0.1)`,
    replace: `15 dígitos significativos (<code>0.30000000000000004</code>, que é quanto dá 0,1 + 0,2 em <code>float8</code>, vira <code>0.3</code>)`,
  },
  {
    find: svgFigure('Fan-out: um pagamento repetido por item', 1),
    replace: ``,
  },
  {
    find: `(o <em>fan-out</em>). O <code>count(DISTINCT p.id)</code>`,
    replace: `(o <em>fan-out</em>, que a <a href="#c05-5">figura do capítulo 5</a> deixa ver linha a linha). O <code>count(DISTINCT p.id)</code>`,
  },
  {
    find: `(o capítulo de normalização discute o critério)`,
    replace: `(o <a href="#c11-3">capítulo 11</a> discute o critério)`,
  },
  {
    find: `o truque do capítulo de normalização)`,
    replace: `o truque do <a href="#c11-6">capítulo 11</a>)`,
  },
  {
    find: `como o capítulo de padrões de modelagem detalha`,
    replace: `como o <a href="#c12-1">capítulo 12</a> detalha`,
  },
  {
    find: `assunto do capítulo de busca textual.`,
    replace: `assunto do <a href="#c10-7">capítulo 10</a>.`,
  },
  {
    find: `páginas que o visibility map ainda`,
    replace: `páginas que o <a href="#c14-5">visibility map</a> ainda`,
  },
];
