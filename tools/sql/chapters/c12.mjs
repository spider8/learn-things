import { drawing, exercise, svgFigure } from './marks.mjs';

export const edits = [
  // c12-1: o que decide a escolha é quantas linhas cada operação toca
  {
    find: svgFigure('A mesma subárvore nas quatro representações'),
    replace: drawing('tree-representations', 'A mesma árvore guardada de quatro jeitos', 'Troque a operação: o que uma representação ganha na leitura, ela paga na escrita. As buscas supõem um índice para cada condição. Na <em>closure table</em>, o segundo número é o da tabela <code>categorias</code>, onde estão os nomes.'),
  },

  // c12-2: o locale decide se o acento passa; uma dica que aponta a direção
  {
    find: `renomear uma categoria reescreve a subárvore, e acentos e espaços nem são rótulos válidos (o <code>ltree</code> aceita letras, dígitos, <code>_</code> e, desde o PostgreSQL 16, <code>-</code>).`,
    replace: `renomear uma categoria reescreve a subárvore. Os caracteres também limitam: o <code>ltree</code> aceita letras, dígitos, <code>_</code> e, desde o PostgreSQL 16, <code>-</code>. Espaço nunca passa, e acento depende do locale do banco: <code>eletrônicos</code> funciona aqui e falha num banco com o locale <code>C</code>.`,
  },
  {
    find: `<template class="x-hints"><div class="x-hint">O caminho de Casa é <code>'7'</code>.`,
    replace: `<template class="x-hints"><div class="x-hint">O caminho de um descendente começa pelo caminho do ancestral. Qual operador do <code>ltree</code> pergunta isso, e o que ele responde quando os dois caminhos são iguais?</div><div class="x-hint">O caminho de Casa é <code>'7'</code>.`,
  },

  // c12-7: as vigências, o now() com duas sessões, os dois tempos
  {
    find: `<h3>Tabela de histórico</h3>`,
    replace: `${drawing('price-timeline', 'As vigências de um preço', 'Uma linha do tempo por produto, e três pedidos: ler um dia, gravar um preço novo e exigir que um período esteja coberto. Arraste o início para trás de 1º de janeiro e para a frente.')}

<h3>Tabela de histórico</h3>`,
  },
  {
    find: `Para histórico de <em>transação</em> (o que o banco sabia), <code>now()</code> é o certo, e as versões vazias podem ser descartadas no trigger.</p>`,
    replace: `Para histórico de <em>transação</em> (o que o banco sabia), <code>now()</code> é a escolha comum, porque tudo que uma transação grava recebe a mesma hora, e as versões vazias podem ser descartadas no trigger.</p>

<p>Com duas sessões aparece outro problema. <code>now()</code> é a hora em que a transação <strong>começou</strong>, não a ordem em que elas confirmam. A sessão A começa; a B começa depois, muda o endereço do cliente 1 e confirma. Quando A muda o mesmo cliente, <code>OLD.desde</code> é mais novo que o <code>now()</code> dela, e o <code>UPDATE</code> falha com <code>range lower bound must be less than or equal to range upper bound</code> (<code>22000</code>). É raro, e repetir a transação resolve, porque ela recomeça com um <code>now()</code> novo.</p>

<p>Se repetir não é possível, há dois remédios, e cada um cobra alguma coisa. Usar <code>greatest(now(), OLD.desde)</code> nos dois lugares do trigger não falha, mas pode gravar um intervalo vazio. Usar <code>clock_timestamp()</code> mantém a ordem dentro de cada linha, mas duas linhas da mesma transação passam a ter horas diferentes. E um limite sobra nos três casos: uma transação que começou às 9:59 e confirmou às 10:01 aparece no histórico como se já valesse às 10:00, quando nenhuma outra sessão a via.</p>`,
  },
  {
    find: `<div class="x-example" id="c12-x38" data-mode="rollback">`,
    replace: `${drawing('bitemporal-plane', 'O salário nas duas dimensões de tempo', 'Na horizontal, quando o salário valia; na vertical, quando o banco soube. Cada linha da tabela é um retângulo, e a constraint de exclusão diz só que eles não se sobrepõem.')}

<div class="x-example" id="c12-x38" data-mode="rollback">`,
  },
  {
    find: `</section>
<section class="sec" id="c12-8">`,
    replace: `
${exercise({
      id: 'c12-e35', number: 35, title: 'O reajuste valia desde antes', level: 3, check: 'script', attributes: 'data-ordered="1"',
      task: `<p>Em <code>2025-04-20 14:00-03</code>, o RH descobre que o salário de 13.200 do funcionário 8 valia desde 15 de janeiro, e não desde 1º de fevereiro. Grave a correção em <code>salarios_bitemporal</code> sem perder o que se sabia antes: as perguntas sobre o que o banco dizia até esse instante devem continuar com as mesmas respostas.</p>`,
      hints: [
        'No registro atual, qual linha está errada? É a que diz que 20 de janeiro valia 12.500. As outras podem ficar como estão.',
        'Não mude <code>valido</code> nem <code>salario</code> da linha errada: feche o tempo de registro dela com <code>tstzrange(lower(registrado), …)</code>.',
        'O período de 1º de janeiro a 1º de fevereiro fica sem registro aberto. Duas linhas novas o cobrem: 12.500 até 15 de janeiro e 13.200 daí até 1º de fevereiro.',
      ],
      solution: `UPDATE salarios_bitemporal
SET registrado = tstzrange(lower(registrado), '2025-04-20 14:00-03')
WHERE funcionario_id = 8 AND valido @> date '2025-01-20' AND upper_inf(registrado);

INSERT INTO salarios_bitemporal VALUES
  (8, 12500, '[2025-01-01,2025-01-15)', '[2025-04-20 14:00-03,)'),
  (8, 13200, '[2025-01-15,2025-02-01)', '[2025-04-20 14:00-03,)');`,
      verify: `SELECT d.dia, v.visto_em, s.salario
FROM (VALUES (date '2025-01-10'), (date '2025-01-20'), (date '2025-02-15')) AS d(dia)
CROSS JOIN (VALUES (timestamptz '2025-02-20 12:00-03'), (timestamptz '2025-04-01 12:00-03'), (timestamptz '2025-05-01 12:00-03')) AS v(visto_em)
LEFT JOIN salarios_bitemporal s ON s.funcionario_id = 8 AND s.valido @> d.dia AND s.registrado @> v.visto_em
ORDER BY d.dia, v.visto_em;`,
      explain: `<p>Um <code>UPDATE … SET valido = …</code> na linha existente acertaria a resposta de hoje e mudaria a de ontem: quem perguntasse o que a folha dizia em 1º de abril acharia uma data que ninguém conhecia. A conferência deste exercício faz as duas perguntas, em três dias e em três momentos.</p>
<p>A ordem dos comandos importa. Se as linhas novas entram antes de a antiga ser fechada, as duas afirmam coisas diferentes sobre janeiro no mesmo registro, e a constraint de exclusão responde <code>23P01</code>. Fechar também a linha dos 13.200 e regravá-la com o período inteiro, de 15 de janeiro em diante, dá as mesmas respostas.</p>`,
    })}

${exercise({
      id: 'c12-e36', number: 36, title: 'Vitrine só com preço', level: 2, check: 'script', attributes: 'data-ordered="1"',
      task: `<p>Crie a tabela <code>vitrine</code> com <code>produto_id int</code> e <code>periodo tstzrange</code>. A chave primária deve impedir que o mesmo produto tenha dois períodos sobrepostos, e uma FK temporal deve garantir que todo o período tem preço em <code>precos_hist</code>. Depois, ponha na vitrine o produto 4 de <code>2025-04-15 00:00-03</code> a <code>2025-06-15 00:00-03</code>.</p>`,
      hints: [
        'A chave primária é temporal, como a de <code>precos_hist</code>: a coluna de período leva <code>WITHOUT OVERLAPS</code>.',
        'Na FK, a palavra <code>PERIOD</code> aparece dos dois lados, antes da coluna de período de cada tabela.',
      ],
      solution: `CREATE TABLE vitrine (
  produto_id int,
  periodo    tstzrange,
  PRIMARY KEY (produto_id, periodo WITHOUT OVERLAPS),
  FOREIGN KEY (produto_id, PERIOD periodo) REFERENCES precos_hist (produto_id, PERIOD vigencia)
);
INSERT INTO vitrine VALUES (4, '[2025-04-15 00:00-03, 2025-06-15 00:00-03)');`,
      verify: `SELECT contype::text AS tipo, pg_get_constraintdef(oid) AS conteudo
FROM pg_constraint WHERE conrelid = 'vitrine'::regclass AND contype IN ('p', 'f')
UNION ALL
SELECT 'linha', produto_id || ' ' || periodo FROM vitrine
ORDER BY 1, 2;`,
      explain: `<p>O período passa por três preços: 139,90 até 1º de maio, 119,90 em maio e 129,90 desde junho. Nenhuma linha de <code>precos_hist</code> o cobre sozinha, e a FK aceita, porque olha a união das vigências. Uma FK comum, com <code>periodo</code> referenciando <code>vigencia</code>, exigiria um intervalo idêntico ao de uma das linhas.</p>
<p>Agora tente encurtar a vigência de maio para terminar no dia 20: a FK também protege esse lado, e o <code>UPDATE</code> falha com <code>23503</code>, porque abriria um buraco embaixo da vitrine.</p>`,
    })}
</section>
<section class="sec" id="c12-8">`,
  },

  // c12-9: a leitura velha, desenhada, e a condição que devolve zero linhas
  {
    find: `<h3>Histórico de estados</h3>`,
    replace: `${drawing('state-machine-race', 'Duas decisões com a mesma leitura', 'O grafo diz o que pode; a condição no <code>UPDATE</code> diz que ainda pode. O pedido 2 está pago, e as duas sessões leem isso antes de gravar.')}

<h3>Histórico de estados</h3>`,
  },
  {
    find: `</section>
<section class="sec" id="c12-10">`,
    replace: `
${exercise({
      id: 'c12-e37', number: 37, title: 'Cancelar só se ainda der', level: 2, check: 'result',
      task: `<p>A tela de cancelamento mostrou os pedidos 2 e 6, os dois pagos. Entre a leitura e o clique, outra sessão enviou o pedido 2 (é o que o código inicial simula: mantenha essas linhas). Escreva um comando que cancele os dois <strong>só se ainda estiverem pagos</strong> e devolva uma linha para cada um: <code>id</code> e <code>cancelou</code> (<code>true</code> ou <code>false</code>).</p>`,
      starter: `INSERT INTO sm_pedidos VALUES (6, 'pago');
UPDATE sm_pedidos SET status = 'enviado' WHERE id = 2;   -- a outra sessão

-- seu comando:
`,
      hints: [
        'O estado que a tela leu entra na condição do <code>UPDATE</code>. O pedido que mudou não é encontrado, e não há erro.',
        '<code>UPDATE … RETURNING id</code> devolve só os que mudaram. Ponha-o num <code>WITH</code> e compare com a lista dos dois ids.',
      ],
      solution: `INSERT INTO sm_pedidos VALUES (6, 'pago');
UPDATE sm_pedidos SET status = 'enviado' WHERE id = 2;   -- a outra sessão

WITH cancelados AS (
  UPDATE sm_pedidos SET status = 'cancelado'
  WHERE id IN (2, 6) AND status = 'pago'
  RETURNING id
)
SELECT v.id, v.id IN (SELECT id FROM cancelados) AS cancelou
FROM (VALUES (2), (6)) AS v(id);`,
      explain: `<p>Sem <code>status = 'pago'</code>, o trigger recusa o pedido 2 com <code>23514</code> e o comando inteiro volta atrás: o pedido 6, que podia ser cancelado, também fica como estava. Com a condição, o pedido 2 não é encontrado, o 6 é cancelado, e a aplicação sabe qual foi qual.</p>
<p>Para um pedido só, basta olhar o número de linhas afetadas, que o driver devolve (<code>rowCount</code> no <code>pg</code>). Zero não é falha: é a notícia de que a decisão foi tomada com uma leitura velha, e a tela precisa ler de novo.</p>`,
    })}
</section>
<section class="sec" id="c12-10">`,
  },

  // c12-11: o que há dentro do v7, e onde cada chave cai
  {
    find: `48 bits de timestamp em milissegundos seguidos de bits aleatórios. Ordenável por tempo de criação.`,
    replace: `48 bits de timestamp em milissegundos, 12 bits que no PostgreSQL guardam a fração do milissegundo, e o resto aleatório. Ordenável por tempo de criação, e os valores de uma mesma sessão saem em ordem mesmo dentro do mesmo milissegundo.`,
  },
  {
    find: `<div class="x-example" id="c12-x54" data-mode="rollback">`,
    replace: `${drawing('uuid-btree-locality', 'Onde caem as últimas 100 chaves', 'As folhas do índice da chave primária, da menor chave à maior, para as mesmas 50.000 linhas. Cada folha tocada precisa estar na memória, e depois de um checkpoint vai inteira para o WAL (<a href="#c22-9">capítulo 22</a>).')}

<div class="x-example" id="c12-x54" data-mode="rollback">`,
  },
  {
    find: `que vimos no capítulo de normalização, amarra`,
    replace: `que vimos no <a href="#c11-6">capítulo 11</a>, amarra`,
  },
  {
    find: `do <code>preco_unitario</code> no capítulo de normalização`,
    replace: `do <code>preco_unitario</code> no <a href="#c11-8">capítulo 11</a>`,
  },
  {
    find: `assunto do capítulo de segurança.`,
    replace: `assunto do <a href="#c27-5">capítulo 28</a>.`,
  },
  {
    find: `O capítulo de segurança aprofunda`,
    replace: `O <a href="#c27-5">capítulo 28</a> aprofunda`,
  },
  {
    find: `O exercício 30 implementa isso`,
    replace: `O exercício 33 implementa isso`,
  },
  {
    find: `A resposta padrão é <code>WITH RECURSIVE</code>:`,
    replace: `A resposta padrão é o <code>WITH RECURSIVE</code> do <a href="#c07-6">capítulo 7</a>:`,
  },
  {
    find: `O PostgreSQL 14 trouxe a cláusula <code>CYCLE</code>, do padrão SQL, que marca`,
    replace: `A cláusula <code>CYCLE</code>, também do <a href="#c07-7">capítulo 7</a>, marca`,
  },
  // c12-8: o PgBouncer 1.26 acompanha o search_path do PostgreSQL 18 (ver o capítulo 30)
  {
    find: `<code>SET search_path</code> fora de uma transação vaza para a próxima requisição que pegar a conexão: use`,
    replace: `<code>SET search_path</code> fora de uma transação pode vazar para a próxima requisição que pegar a conexão (vaza sempre até o PgBouncer 1.25): use`,
  },
];
