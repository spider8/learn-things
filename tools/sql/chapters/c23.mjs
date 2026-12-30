// Capítulo 23, B+tree, LSM e colunar: por que uma queda no meio de um split não quebra a árvore, a conta da
// amplificação de escrita e o que há de novo no bitmap em relação ao capítulo 14.
import { drawing, quiz, svgFigure } from './marks.mjs';

export const edits = [
  {
    find: `<p>Veja o primeiro split de uma árvore. Uma folha de <code>int</code> comporta 407 entradas.`,
    replace: `<p>O terceiro passo muda outra página, e o servidor pode cair antes dele. A árvore não quebra por causa da ordem. A página nova e o link para ela são gravados juntos, num registro só do WAL, <strong>antes</strong> de o pai saber. Nesse intervalo a busca já funciona: quem chega pelo pai antigo vê que a chave passa da high key e anda uma página para a direita. A página da esquerda fica marcada como split incompleto, e a próxima inserção que passar por ela põe a separadora que falta no pai.</p>
${drawing('btree-split', 'Uma folha cheia vira duas',
  'Folha cheia vira duas, e o pai ganha uma separadora. Em ordem, só a última se divide e as outras ficam 90% cheias; fora de ordem, qualquer uma se divide ao meio.')}
<p>Veja o primeiro split de uma árvore. Uma folha de <code>int</code> comporta 407 entradas.`,
  },
  {
    find: `<h3>Sequencial versus aleatório</h3>`,
    replace: `${quiz({
      id: 'c23-q8',
      question: `Na tabela <code>sp</code>, antes dos ímpares, a folha do bloco 2 guarda os pares de 734 a 1.464 e tem high key 1.466. Entram os ímpares de 735 a 815, 41 chaves, e o último não cabe. O que o pai ganha?`,
      right: `Uma separadora perto do meio da folha, <code>1058</code>, apontando para o bloco novo.`,
      wrong: [
        `A separadora <code>815</code>, apontando para o bloco novo: a chave que não coube abre a página nova.`,
        `A separadora <code>1466</code>, apontando para o bloco novo, que fica no fim da folha antiga.`,
        `Nada: o pai só muda quando a árvore ganha um nível.`,
      ],
      why: `<p>A folha tem 366 chaves mais as 41 novas. O PostgreSQL procura o ponto em que as duas metades ficam com o mesmo espaço, e ele cai depois da 203ª chave: as 41 novas e os 162 pares de 734 a 1.056. A primeira chave que muda de página é 1.058. Ela vira a high key da esquerda e a separadora do pai. A chave que provocou o split fica na página antiga, porque 815 é menor que 1.058. Confira com <code>bt_page_items('sp_pkey', 3)</code>, a página do pai.</p>`,
    })}
<h3>Sequencial versus aleatório</h3>`,
  },
  {
    find: `<code>amplif_escrita</code> é a razão entre linhas gravadas em SSTables e escritas do usuário. A última`,
    replace: `<code>amplif_escrita</code> é a razão entre linhas gravadas em SSTables e escritas do usuário. Antes da compaction ela dá 0,82, menos que 1, por dois motivos: quatro das 22 escritas ainda só estão na memória, e o brinquedo não conta o WAL. Contando, seriam 40 gravações para 22 escritas, 1,82. A última`,
  },
  {
    find: `com 4 ou 5 níveis, uma amplificação na casa das dezenas é comum. Na B+tree, mudar 100 bytes pode custar uma página de 8 KB mais o full-page write do WAL.</li>`,
    replace: `com 4 ou 5 níveis, uma amplificação na casa das dezenas é comum. Na B+tree, mudar 100 bytes pode custar uma página de 8 KB mais o full-page write do WAL. A conta dos dois vem logo abaixo.</li>`,
  },
  {
    find: `e durante uma compaction grande precisa de espaço livre igual ao dos arquivos de entrada.</li>
</ul>`,
    replace: `e durante uma compaction grande precisa de espaço livre igual ao dos arquivos de entrada.</li>
</ul>
<p>Faça a conta da escrita com 1 TB de dados, memtable de 64 MB, um primeiro nível de 256 MB e razão 10. Os níveis seguintes têm 2,5 GB, 25 GB, 250 GB e 2,5 TB: são cinco. Cada byte vai uma vez ao WAL, uma vez ao flush e até dez vezes a cada um dos quatro degraus seguintes, algo entre 20 e 40 gravações, todas em sequência. Na B+tree, mudar 100 bytes numa folha fria grava a página de 8.192 bytes, 82 vezes o que mudou. Se for a primeira mudança depois do checkpoint, outra cópia vai para o WAL e a conta chega a 164, numa posição aleatória do disco.</p>
<p>A B+tree melhora muito quando a mesma folha recebe várias mudanças antes de ir ao disco, porque a página é gravada uma vez por todas elas. É o caso das chaves em ordem. O LSM compensa quando as chaves chegam espalhadas, e aí ganha tanto na quantidade quanto na ordem das gravações.</p>`,
  },
  {
    find: `<strong>Cassandra</strong> e <strong>ScyllaDB</strong> (C++, arquitetura shard-per-core) usam LSM com compaction size-tiered por padrão.`,
    replace: `<strong>Cassandra</strong> usa LSM com compaction size-tiered por padrão, e o <strong>ScyllaDB</strong> (C++, arquitetura shard-per-core), uma variante incremental dela, que compacta em pedaços para precisar de menos espaço livre.`,
  },
  {
    find: `-- SELECT uf, sum(valor) FROM read_parquet('s3://bucket/vendas/*.parquet') GROUP BY uf;`,
    replace: `-- SELECT r['uf'], sum(r['valor']) FROM read_parquet('s3://bucket/vendas/*.parquet') r GROUP BY r['uf'];`,
  },
  {
    find: `<p>Entre o Index Scan (um acesso ao heap por entrada, na ordem do índice) e o Seq Scan, o PostgreSQL tem um meio-termo: o <strong>Bitmap Index Scan</strong> percorre o índice e, em vez de ir ao heap, marca os TIDs num bitmap em memória (o <code>TIDBitmap</code>). Depois, o <strong>Bitmap Heap Scan</strong> visita as páginas do heap <em>em ordem física</em>, cada página uma vez só. Bitmaps de índices diferentes podem ser combinados com <code>BitmapAnd</code> e <code>BitmapOr</code>.</p>`,
    replace: `<p>O capítulo 14 mostrou o plano: o <strong>Bitmap Index Scan</strong> marca endereços sem ir ao heap, e o <strong>Bitmap Heap Scan</strong> visita as páginas em ordem física, cada uma uma vez só. Falta a estrutura que guarda as marcas, o <code>TIDBitmap</code>, porque é o tamanho dela que decide se o plano sai exato ou <em>lossy</em>.</p>`,
  },
  {
    find: `o que muda é o trabalho de CPU de rechecar dezenas de milhares de tuplas.`,
    replace: `o que muda é o trabalho de CPU de rechecar mais de 150 mil tuplas para achar 15 mil.`,
  },
  {
    find: `<p>O índice BRIN guarda, para cada faixa de 128 páginas (por padrão), o mínimo e o máximo da coluna. Ele só pode produzir bitmaps lossy, porque não sabe quais tuplas da faixa servem. Em colunas correlacionadas com a ordem física (timestamps de inserção, IDs crescentes), é minúsculo e muito eficaz: é a <em>zone map</em> dos column stores, dentro do PostgreSQL.</p>`,
    replace: `<p>Um column store guarda o mínimo e o máximo de cada bloco de coluna e pula os blocos que não podem servir. Essa tabelinha se chama <em>zone map</em>, e o BRIN do capítulo 14 é a mesma ideia sobre páginas de linhas: um mínimo e um máximo para cada faixa de 128 páginas. Ele não sabe quais tuplas da faixa servem, e por isso só produz bitmaps lossy. A eficácia dos dois depende da mesma coisa, a ordem física acompanhar a coluna.</p>`,
  },
  {
    find: svgFigure('Componentes de uma LSM-tree'),
    replace: '',
  },
  {
    find: `<h3>Um LSM de brinquedo, em SQL</h3>`,
    replace: `${drawing('lsm-walk', 'Uma LSM-tree por dentro',
      'Nada é alterado depois de gravado: a versão nova esconde a velha, e a lápide esconde o que foi apagado. A compaction junta tudo e fica com a mais nova.')}
<p>A figura tem dois níveis; num banco grande costuma haver quatro ou cinco abaixo de L0. Em L0 as faixas das SSTables se sobrepõem, porque cada flush grava o que por acaso estava na memória, e uma leitura pode ter de olhar todas. De L1 para baixo, no jeito do RocksDB, cada nível é dividido em arquivos de faixas que não se cruzam, e só um deles pode ter a chave. Cada nível guarda dez vezes mais que o de cima.</p>
<h3>Um LSM de brinquedo, em SQL</h3>`,
  },
  {
    find: `O setup deste capítulo criou uma LSM-tree completa com tabelas e PL/pgSQL.`,
    replace: `O setup deste capítulo criou a LSM-tree da figura acima com tabelas e PL/pgSQL, com as mesmas chaves e os mesmos números de escrita.`,
  },
  {
    find: svgFigure('Layout de linhas versus layout de colunas'),
    replace: drawing('row-vs-column-pages', 'A mesma tabela, cortada em linhas ou em colunas',
      'Por linha, somar uma coluna lê todas. Por coluna, lê uma, mas remontar ou gravar uma linha toca todos os blocos.'),
  },
  {
    find: svgFigure('Compaction leveled versus tiered'),
    replace: drawing('compaction-cost', 'O que cada política paga',
      'Uma simulação em que cada flush traz uma memtable cheia. A razão entre níveis regula a troca entre gravar e ler.'),
  },
  {
    find: `<p>A metapage diz onde está a raiz`,
    replace: `${drawing('split-while-searching', 'A busca que chega no meio de um split',
  'O pai estava velho, mas a folha sabe até onde vai. Quem procura além dela anda uma casa para a direita.')}
<p>A metapage diz onde está a raiz`,
  },
  {
    find: `Esse é o <em>bloat</em> de índice.</p>`,
    replace: `Esse é o <em>bloat</em> de índice.</p>
${drawing('index-after-delete', 'Para onde vai o espaço apagado',
  'Cada azulejo é uma folha, e a altura da tinta é a ocupação dela. O VACUUM só recicla folha totalmente vazia.')}`,
  },
  {
    find: `<div class="x-quiz" id="c23-q6">`,
    replace: `${quiz({
      id: 'c23-q9',
      question: `A aplicação grava 20 MB/s sem parar, e o disco sustenta 200 MB/s de escrita. No seu teste, a LSM gravou 14 bytes por byte recebido com leveled e 5 com tiered. O que acontece com leveled?`,
      right: `A compaction nunca alcança: ela precisaria de 280 MB/s. Os arquivos do L0 se acumulam até o banco frear as escritas.`,
      wrong: [
        `Funciona, porque a aplicação só usa 20 dos 200 MB/s do disco.`,
        `Funciona, só que com a leitura mais lenta nos horários de pico.`,
        `As escritas ficam 14 vezes mais lentas desde o primeiro minuto.`,
      ],
      why: `<p>A conta é 20 × 14 = 280 MB/s contra 200. Com tiered seriam 100, e cabe. No começo ninguém percebe, porque a escrita só espera o WAL e a memtable. A dívida cresce em segundo plano, e quando há arquivos demais no L0, o RocksDB primeiro atrasa as escritas e depois as para (<em>write stall</em>). Leveled só seria a escolha se a carga tivesse folgas em que a compaction pagasse a dívida, ou com um disco mais rápido.</p>`,
    })}
<div class="x-quiz" id="c23-q6">`,
  },
  {
    find: `para nem ir ao heap.</p>`,
    replace: `para nem ir ao heap. O PostgreSQL 19 traz isso para dentro do servidor: <code>REPACK (CONCURRENTLY) t USING INDEX i</code> copia a tabela em ordem com leituras e escritas passando, e só pede <code>ACCESS EXCLUSIVE</code> na troca dos arquivos.</p>`,
  },
  {
    find: `vai para o TOAST, comprimido com <code>pglz</code>:</p>`,
    replace: `vai para o TOAST, comprimido com <code>pglz</code>, o padrão até o 18 (o 19 passou a <code>lz4</code>):</p>`,
  },
  {
    find: `A eficácia dos dois depende da mesma coisa, a ordem física acompanhar a coluna.</p>`,
    replace: `A eficácia dos dois depende da mesma coisa, a ordem física acompanhar a coluna: na <a href="#c14-8">figura do BRIN</a>, escolher uma coluna fora da ordem do arquivo acende todas as faixas.</p>`,
  },
  {
    find: svgFigure('Heap mais índices secundários versus tabela organizada por índice'),
    replace: `${drawing('heap-vs-clustered-lookup', 'O que está escrito na folha', 'A folha do índice secundário guarda um endereço, ou guarda a chave. Quase toda diferença entre os dois vem daí.')}`,
  },
  {
    find: `<div class="x-example" id="c23-x34"`,
    replace: `${drawing('bloom-bits', 'Três bits por chave', 'Um bit apagado prova que a chave não está. Todos acesos só dizem talvez: outras chaves podem tê-los acendido. São o filtro e o hash da <code>sstable_2</code> do setup.')}
<div class="x-example" id="c23-x34"`,
  },
  // 23.8: run, leveled e tiered antes das contas que dependem deles
  {
    find: `<h3>As três amplificações</h3>
<ul>`,
    replace: `<h3>As três amplificações</h3>
<p>As contas a seguir dependem de como a compaction arruma os níveis. Um <em>run</em> é uma sequência ordenada em que cada chave aparece uma vez só, em uma SSTable ou em várias de faixas que não se cruzam: a leitura abre no máximo um arquivo de cada run. Em L0, cada flush é um run. De L1 para baixo há duas políticas. Na <strong>leveled</strong>, cada nível guarda um run só, e o que desce é fundido com o que já estava ali, que é gravado de novo. Na <strong>tiered</strong>, o nível acumula runs e, quando enche, funde todos em um maior, que desce para o nível seguinte.</p>
<ul>`,
  },
  // 23.8: a mesma sstable_2 tem 0,8% na figura e 1,47% na fórmula
  {
    find: `<div class="x-example" id="c23-x35"`,
    replace: `<p>A figura deu 0,8% para a <code>sstable_2</code>, e a fórmula dá 1,47%. Seis chaves com três hashes marcam 18 posições, algumas repetidas, e a fórmula espera uns 16 bits acesos em média. Neste filtro acenderam só 13, e a figura usa os bits contados: (13/64)³. O medido flutua perto disso, porque são só mil tentativas.</p>
<div class="x-example" id="c23-x35"`,
  },
  // c23-e9: a consulta não roda no cartão
  {
    find: `SELECT avg_leaf_density FROM pgstatindex('pedidos_criado_em_idx');
-- 2.`,
    replace: `SELECT avg_leaf_density FROM pgstatindex('pedidos_criado_em_idx');   -- da extensão pgstattuple
-- 2.`,
  },
  // c23-e6: um BRIN ocuparia menos páginas ainda
  {
    find: `Crie um índice chamado <code>nums_k8_compacto</code> sobre <code>k8</code>`,
    replace: `Crie um índice B-tree chamado <code>nums_k8_compacto</code> sobre <code>k8</code>`,
  },
];
