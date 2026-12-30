import { drawing, svgFigure } from './marks.mjs';

export const edits = [
  // c14-1: a árvore parada vira uma busca que anda
  {
    find: svgFigure('Estrutura de uma B-tree: metapage, raiz, páginas internas, folhas encadeadas e ponteiros para o heap'),
    replace: drawing('btree-search', 'A chave primária de eventos, da raiz à linha', 'A busca desce uma página por nível e só então visita a tabela. Num intervalo, a descida acontece uma vez, e as folhas vizinhas entregam o resto. A árvore é a chave primária de <code>eventos</code> como está no disco; os números das páginas vêm dos exemplos abaixo.'),
  },

  // c14-3: a ordem das colunas como o trecho que se lê
  {
    find: `<h3>Ordem de saída e LIMIT</h3>`,
    replace: `${drawing('composite-index-order', 'A mesma consulta nos dois índices', 'A regra “igualdade antes, intervalo depois” é só o desejo de ler um trecho contínuo. Cada tira são as 200.000 entradas do índice, na ordem dele; embaixo, o trecho lido, de perto: verde é o que serve, vermelho é o que foi lido à toa. Os triângulos marcam onde cada descida pousou, e as duas últimas condições usam índices com <code>usuario_id</code>, das seções abaixo.')}

<h3>Ordem de saída e LIMIT</h3>`,
  },

  // c14-7: a ordem das visitas, a memória curta e o AND
  {
    find: `<div class="x-example" id="c14-x30"`,
    replace: `${drawing('bitmap-scan', 'As mesmas linhas, por caminhos diferentes', 'O bitmap troca a ordem das chaves pela ordem do arquivo: cada página é visitada uma vez. Sem memória, ele guarda só a página, e as linhas são conferidas de novo. As consultas são as dos exemplos “Lossy com work_mem pequeno” e “BitmapAnd”, mais abaixo.')}

<div class="x-example" id="c14-x30"`,
  },

  // c14-8: as faixas do BRIN
  {
    find: `<div class="x-example" id="c14-x42"`,
    replace: `${drawing('brin-ranges', 'As faixas que um BRIN descarta', 'O BRIN não diz onde está a linha, diz onde ela não está. Só funciona se a ordem do arquivo acompanha a coluna.')}

<div class="x-example" id="c14-x42"`,
  },

  // c14-10: a conta que o exercício 28 manda procurar às cegas
  {
    find: `<div class="x-example" id="c14-x51"`,
    replace: `${drawing('access-cost-crossover', 'Em que fração da tabela o índice perde', 'O índice não perde numa porcentagem fixa: perde quando ler pedaços custa mais que ler tudo, e isso depende de as linhas estarem juntas. Os custos são os que o planner calculou para <code>eventos</code>, com um caminho permitido de cada vez.')}

<div class="x-example" id="c14-x51"`,
  },
  {
    find: `a “regra dos 5 a 10%” que circula por aí vale para colunas sem correlação.`,
    replace: `a “regra dos 5 a 10%” que circula por aí não aparece em nenhuma das curvas da figura.`,
  },
  {
    find: `e passa para <code>Seq Scan</code> antes da metade, quando o bitmap já tocaria praticamente todas as páginas.`,
    replace: `e passa para <code>Seq Scan</code> perto da metade. O bitmap já toca todas as páginas desde os 2%; o que cresce daí em diante é o trabalho de montá-lo e de processar cada entrada.`,
  },

  // c14-9: como a árvore cresce, e o lixo que a escrita deixa
  {
    find: `um <code>DELETE</code> marca a linha e deixa as entradas para o <code>VACUUM</code> limpar;`,
    replace: `um <code>DELETE</code> marca a linha e deixa as entradas para o <code>VACUUM</code> limpar, e até lá as buscas passam por elas (<a href="#c19-5">capítulo 19</a>);`,
  },
  {
    find: `<div class="x-example" id="c14-x44" data-mode="rollback">`,
    replace: `<p>A entrada nova não vai para o fim do arquivo: o <code>INSERT</code> desce a árvore até a folha em que a chave cabe na ordem. Se essa folha está cheia, ela se divide em duas (<em>split</em>), e uma chave separadora sobe para a página de cima. Se a de cima também está cheia, ela se divide também, e quando a raiz se divide a árvore ganha um nível.</p>

<p>Quem escolhe onde isso acontece é a ordem das chaves. Chave crescente sempre cai na última folha: o PostgreSQL enche essa folha até 90% e abre outra ao lado. Chave aleatória cai em qualquer folha e divide ao meio folhas do índice inteiro. Medido com 100.000 UUIDs: os da versão 7, crescentes, ocupam 384 folhas, 90% cheias; os da versão 4, aleatórios, umas 520, dois terços cheias. O <a href="#c23-4">capítulo 23</a> abre as páginas e mostra um split.</p>

<div class="x-example" id="c14-x44" data-mode="rollback">`,
  },

  // c14-2: o servidor do app é criado com o provedor builtin e C.UTF-8
  {
    find: `<p>Este banco usa collation <code>C</code>, por isso`,
    replace: `<p>Este banco usa uma collation que compara por bytes (<code>C.UTF-8</code>), por isso`,
  },

  // c14-8: os trigramas das bordas
  {
    find: `<code>'%rust 12%'</code> gera vários trigramas, o GIN intersecta as listas e o <code>Recheck</code> confirma o padrão.`,
    replace: `<code>'%rust 12%'</code> gera vários trigramas, o GIN intersecta as listas e o <code>Recheck</code> confirma o padrão. O trigrama do fim da palavra, <code>"12 "</code>, fica de fora: com o <code>%</code> colado no 12, o título pode continuar, como em “Guia de Rust 126”.`,
  },
  {
    find: `e por isso precisaram do heap.</p>`,
    replace: `e por isso precisaram do heap. O bit apaga e acende na <a href="#c19-7">figura do capítulo 19</a>, com a mesma consulta antes e depois de um <code>UPDATE</code> e de um <code>VACUUM</code>.</p>`,
  },
  {
    find: `É a estrutura de um mecanismo de busca.`,
    replace: `É a estrutura de um mecanismo de busca, e a <a href="#c10-5">figura do capítulo 10</a> percorre as listas de uma consulta.`,
  },
  // c14-e8: um índice de cobertura também serve
  {
    find: `Crie um índice que faça esta consulta usar <code>Index Scan</code> (ou <code>Index Scan Backward</code>) sem nenhum <code>Sort</code> e sem passar pelos eventos de outros usuários:`,
    replace: `Crie um índice que entregue as linhas desta consulta já na ordem, sem nenhum <code>Sort</code> e sem passar pelos eventos de outros usuários. No plano, a leitura aparece como <code>Index Scan</code>, <code>Index Scan Backward</code> ou <code>Index Only Scan</code>:`,
  },
  // c14-4: date_trunc com três argumentos existe desde o 12, e é IMMUTABLE desde o 16
  {
    find: `a versão de <code>date_trunc</code> com três argumentos (PostgreSQL 12+) ou <code>AT TIME ZONE</code>:`,
    replace: `a versão de <code>date_trunc</code> com três argumentos (existe desde o PostgreSQL 12, mas só é imutável desde o 16) ou <code>AT TIME ZONE</code>, em qualquer versão:`,
  },
];
