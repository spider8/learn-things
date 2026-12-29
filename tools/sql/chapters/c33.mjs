// Capítulo 33, catálogo: com que foto ele é lido, e o índice inválido que não conta como índice.
import { drawing, quiz, svgFigure } from './marks.mjs';

export const edits = [
  {
    find: `(veremos na seção sobre os outros bancos).</p>`,
    replace: `(seção 9).</p>
<p>Só que o catálogo não usa a foto da sua transação. O servidor lê <code>pg_class</code> e <code>pg_attribute</code> com uma foto do momento. Uma sessão em <code>REPEATABLE READ</code>, com uma foto de dez minutos atrás, enxerga uma coluna que outra acabou de confirmar, porque não daria para ler as linhas com a definição velha. O preço aparece nos comandos que trocam o arquivo da tabela: depois de um <code>TRUNCATE</code> confirmado por outra sessão, aquela transação antiga encontra a tabela <strong>vazia</strong>, e não como ela era. A documentação chama esses comandos de não seguros para MVCC.</p>`,
  },
  {
    find: `        WHERE i.indrelid = c.conrelid
          AND i.indpred IS NULL`,
    replace: `        WHERE i.indrelid = c.conrelid
          AND i.indisvalid
          AND i.indpred IS NULL`,
  },
  {
    find: `mas cada uma deve ser uma decisão.</p>`,
    replace: `mas cada uma deve ser uma decisão.</p>
<p>O filtro <code>indisvalid</code> está ali por causa do <code>CREATE INDEX CONCURRENTLY</code>. Quando ele falha, deixa para trás um índice que ocupa espaço, é atualizado a cada escrita e não serve a nenhuma consulta. Sem o filtro, a lista diria que a FK está coberta.</p>`,
  },
  {
    find: `WHERE NOT r.indisunique
  AND r.indpred IS NULL AND c.indpred IS NULL
  AND r.indexprs IS NULL AND c.indexprs IS NULL`,
    replace: `WHERE NOT r.indisunique
  AND c.indisvalid
  AND r.indpred IS NULL AND c.indpred IS NULL
  AND r.indexprs IS NULL AND c.indexprs IS NULL`,
  },
  {
    find: `Um índice parcial não conta, porque não cobre todas as linhas. Colunas: <code>tabela</code>`,
    replace: `Um índice parcial não conta, porque não cobre todas as linhas, e um inválido também não, porque nenhuma consulta o usa. Colunas: <code>tabela</code>`,
  },
  {
    find: `        WHERE i.indrelid = c.conrelid AND i.indpred IS NULL
          AND (i.indkey::int2[])[0:cardinality(c.conkey) - 1] @&gt; c.conkey`,
    replace: `        WHERE i.indrelid = c.conrelid AND i.indpred IS NULL AND i.indisvalid
          AND (i.indkey::int2[])[0:cardinality(c.conkey) - 1] @&gt; c.conkey`,
  },
  {
    find: `outro índice <code>coberto_por</code> da mesma tabela, também sem predicado.`,
    replace: `outro índice <code>coberto_por</code> da mesma tabela, também sem predicado e válido (<code>indisvalid</code>).`,
  },
  {
    find: `  AND NOT r.indisunique
  AND r.indpred IS NULL AND c.indpred IS NULL
  AND r.indnatts &lt;= c.indnatts`,
    replace: `  AND NOT r.indisunique
  AND c.indisvalid
  AND r.indpred IS NULL AND c.indpred IS NULL
  AND r.indnatts &lt;= c.indnatts`,
  },
  {
    find: `Uma versão mais rigorosa compararia também <code>indclass</code> (opclasses) e <code>indoption</code> (ordem).</p>`,
    replace: `Sem o <code>indisvalid</code>, um índice que ficou pela metade num <code>CREATE INDEX CONCURRENTLY</code> apareceria como quem cobre, e a lista mandaria remover o único que funciona. Uma versão mais rigorosa compararia também <code>indclass</code> (opclasses) e <code>indoption</code> (ordem).</p>`,
  },
  {
    find: svgFigure('Três backends com caches privados; o backend A faz ALTER TABLE e, no commit, publica mensagens na fila de invalidação em memória compartilhada; B e C as consomem ao adquirir o próximo lock'),
    replace: drawing('catalog-invalidation', 'O aviso de que a tabela mudou',
      'O aviso só sai no COMMIT e é lido por quem pega o lock. Por isso ninguém trabalha com a definição velha depois que ela mudou.'),
  },
  {
    find: `<p>Mais de setenta linhas em oito catálogos.`,
    replace: `${drawing('create-table-rows', 'Quanto cada pedaço escreve',
  'Cada quadrado é uma linha de catálogo. Com tudo ligado são as 71 do exemplo.')}
<p>Mais de setenta linhas em oito catálogos.`,
  },
  {
    find: `<p>A função <code>c33.decodifica_tupla</code> do setup faz isso`,
    replace: `${drawing('tuple-needs-catalog', 'Quem corta os bytes é o catálogo',
  'As três tuplas de amostra, de oito em oito bytes. Mude o que o catálogo diz: os bytes continuam os mesmos.')}
<p>A função <code>c33.decodifica_tupla</code> do setup faz isso`,
  },
  {
    find: `<div class="x-ex" id="c33-e8"`,
    replace: `${quiz({
      id: 'c33-q8',
      question: `<code>CREATE TABLE troca (de_id int REFERENCES loja_cliente (id), para_id int REFERENCES loja_cliente (id))</code>. Quantas linhas novas aparecem em <code>pg_trigger</code>, e de que tabela elas são?`,
      right: `Oito: quatro de <code>troca</code> e quatro de <code>loja_cliente</code>.`,
      wrong: [
        `Quatro, duas de cada tabela, porque as duas chaves apontam para a mesma tabela.`,
        `Oito, todas de <code>troca</code>, que é a tabela que está sendo criada.`,
        `Seis: quatro de <code>troca</code> e duas de <code>loja_cliente</code>, que as chaves dividem.`,
      ],
      why: `<p>As triggers são de cada chave, e não de cada par de tabelas. Uma chave grava duas na filha, para conferir <code>INSERT</code> e <code>UPDATE</code>, e duas na mãe, para reagir a <code>DELETE</code> e <code>UPDATE</code>. Duas chaves gravam o dobro, e apagar um cliente passa a disparar duas buscas em <code>troca</code>, uma por coluna. Confira contando <code>pg_trigger</code> por <code>tgrelid</code>.</p>`,
    })}
<div class="x-ex" id="c33-e8"`,
  },
  {
    find: `troca os arquivos e descarta o temporário. Durante tudo isso, a tabela fica sob <code>ACCESS EXCLUSIVE</code>.</p>`,
    replace: `troca os arquivos e descarta o temporário. Durante tudo isso, a tabela fica sob <code>ACCESS EXCLUSIVE</code>. A <a href="#c02-11">figura do capítulo 2</a> compara os três preços: só o catálogo, a leitura e a reescrita.</p>`,
  },
  {
    find: `(o capítulo de locks e o de migrations tratam disso)`,
    replace: `(o <a href="#c20-8">capítulo 20</a> e o <a href="#c28-1">capítulo 29</a> tratam disso)`,
  },
  {
    find: `é um erro conhecido de quem usa pools que preparam statements`,
    replace: `é o erro que o <a href="#c21-10">capítulo 21</a> provocou, e em produção ele aparece em pools que preparam statements`,
  },
  // decodifica_tupla: para o servidor, qualquer byte diferente de zero é true
  {
    find: `(get_byte(chunk, 0) = 1)::text`,
    replace: `(get_byte(chunk, 0) <> 0)::text`,
  },
];
