// Os exercícios do playground de SQL, em português: a fonte lida pelo tools/sql/extract.mjs.
// Nomes de tabelas e colunas são em inglês; o texto e os dados são em português.

// O esquema das tabelas que os exercícios usam: as da loja, as do capítulo 16 e as que um `prep` cria.
export const SCHEMA = {
  'public.reviews': {
    name: 'reviews',
    schema: 'public',
    rows: 128,
    columns: [
      { name: 'id', type: 'integer', nullable: false, key: 'PK' },
      { name: 'product_id', type: 'integer', nullable: false, key: 'FK → products' },
      { name: 'customer_id', type: 'integer', nullable: false, key: 'FK → customers' },
      { name: 'rating', type: 'integer', nullable: false, key: '' },
      { name: 'comment', type: 'text', nullable: true, key: '' },
      { name: 'created_at', type: 'date', nullable: false, key: '' },
    ],
  },
  'public.categories': {
    name: 'categories',
    schema: 'public',
    rows: 15,
    columns: [
      { name: 'id', type: 'integer', nullable: false, key: 'PK' },
      { name: 'name', type: 'text', nullable: false, key: 'UNIQUE' },
      { name: 'parent_id', type: 'integer', nullable: true, key: 'FK → categories' },
    ],
  },
  'public.customers': {
    name: 'customers',
    schema: 'public',
    rows: 30,
    columns: [
      { name: 'id', type: 'integer', nullable: false, key: 'PK' },
      { name: 'name', type: 'text', nullable: false, key: '' },
      { name: 'email', type: 'text', nullable: false, key: 'UNIQUE' },
      { name: 'city', type: 'text', nullable: true, key: '' },
      { name: 'state', type: 'character(2)', nullable: true, key: '' },
      { name: 'created_at', type: 'date', nullable: false, key: '' },
      { name: 'referred_by', type: 'integer', nullable: true, key: 'FK → customers' },
    ],
  },
  'public.employees': {
    name: 'employees',
    schema: 'public',
    rows: 20,
    columns: [
      { name: 'id', type: 'integer', nullable: false, key: 'PK' },
      { name: 'name', type: 'text', nullable: false, key: '' },
      { name: 'job_title', type: 'text', nullable: false, key: '' },
      { name: 'department', type: 'text', nullable: false, key: '' },
      { name: 'manager_id', type: 'integer', nullable: true, key: 'FK → employees' },
      { name: 'salary', type: 'numeric(10,2)', nullable: false, key: '' },
      { name: 'hired_at', type: 'date', nullable: false, key: '' },
    ],
  },
  'public.order_items': {
    name: 'order_items',
    schema: 'public',
    rows: 600,
    columns: [
      { name: 'order_id', type: 'integer', nullable: false, key: 'PK, FK → orders' },
      { name: 'product_id', type: 'integer', nullable: false, key: 'PK, FK → products' },
      { name: 'quantity', type: 'integer', nullable: false, key: '' },
      { name: 'unit_price', type: 'numeric(10,2)', nullable: false, key: '' },
    ],
  },
  'public.payments': {
    name: 'payments',
    schema: 'public',
    rows: 224,
    columns: [
      { name: 'id', type: 'integer', nullable: false, key: 'PK' },
      { name: 'order_id', type: 'integer', nullable: false, key: 'FK → orders' },
      { name: 'method', type: 'text', nullable: false, key: '' },
      { name: 'value', type: 'numeric(10,2)', nullable: false, key: '' },
      { name: 'paid_at', type: 'timestamp with time zone', nullable: true, key: '' },
    ],
  },
  'public.orders': {
    name: 'orders',
    schema: 'public',
    rows: 240,
    columns: [
      { name: 'id', type: 'integer', nullable: false, key: 'PK' },
      { name: 'customer_id', type: 'integer', nullable: false, key: 'FK → customers' },
      { name: 'created_at', type: 'timestamp with time zone', nullable: false, key: '' },
      { name: 'status', type: 'text', nullable: false, key: '' },
      { name: 'coupon', type: 'text', nullable: true, key: '' },
    ],
  },
  'public.products': {
    name: 'products',
    schema: 'public',
    rows: 34,
    columns: [
      { name: 'id', type: 'integer', nullable: false, key: 'PK' },
      { name: 'name', type: 'text', nullable: false, key: '' },
      { name: 'category_id', type: 'integer', nullable: false, key: 'FK → categories' },
      { name: 'price', type: 'numeric(10,2)', nullable: false, key: '' },
      { name: 'stock', type: 'integer', nullable: false, key: '' },
      { name: 'active', type: 'boolean', nullable: false, key: '' },
      { name: 'attributes', type: 'jsonb', nullable: false, key: '' },
      { name: 'tags', type: 'text[]', nullable: false, key: '' },
    ],
  },
  'c16.returns': {
    name: 'returns',
    schema: 'c16',
    rows: 12000,
    columns: [
      { name: 'id', type: 'integer', nullable: false, key: 'PK' },
      { name: 'sale_id', type: 'integer', nullable: false, key: 'FK → sales' },
      { name: 'reason', type: 'text', nullable: false, key: '' },
    ],
  },
  'c16.imports': {
    name: 'imports',
    schema: 'c16',
    rows: 41000,
    columns: [
      { name: 'id', type: 'integer', nullable: false, key: 'PK' },
      { name: 'user_id', type: 'integer', nullable: false, key: '' },
      { name: 'batch', type: 'text', nullable: false, key: '' },
    ],
  },
  'c16.daily_summary': {
    name: 'daily_summary',
    schema: 'c16',
    rows: 0,
    columns: [
      { name: 'day', type: 'date', nullable: false, key: 'PK' },
      { name: 'sales', type: 'integer', nullable: false, key: '' },
      { name: 'revenue', type: 'numeric(12,2)', nullable: false, key: '' },
    ],
  },
  'c16.users': {
    name: 'users',
    schema: 'c16',
    rows: 20000,
    columns: [
      { name: 'id', type: 'integer', nullable: false, key: 'PK' },
      { name: 'email', type: 'text', nullable: false, key: '' },
      { name: 'name', type: 'text', nullable: false, key: '' },
      { name: 'document', type: 'character(11)', nullable: false, key: '' },
      { name: 'state', type: 'character(2)', nullable: false, key: '' },
      { name: 'plan', type: 'text', nullable: true, key: '' },
      { name: 'score', type: 'integer', nullable: false, key: '' },
      { name: 'created_at', type: 'timestamp with time zone', nullable: false, key: '' },
    ],
  },
  'c16.sales': {
    name: 'sales',
    schema: 'c16',
    rows: 120000,
    columns: [
      { name: 'id', type: 'integer', nullable: false, key: 'PK' },
      { name: 'user_id', type: 'integer', nullable: false, key: 'FK → users' },
      { name: 'created_at', type: 'timestamp with time zone', nullable: false, key: '' },
      { name: 'status', type: 'text', nullable: false, key: '' },
      { name: 'channel', type: 'text', nullable: true, key: '' },
      { name: 'total', type: 'numeric(10,2)', nullable: false, key: '' },
      { name: 'discount', type: 'numeric(10,2)', nullable: true, key: '' },
      { name: 'coupon', type: 'text', nullable: true, key: '' },
    ],
  },
  'ex:arquivar-avaliacoes.reviews_archive': {
    name: 'reviews_archive',
    schema: 'ex:arquivar-avaliacoes',
    rows: 0,
    columns: [
      { name: 'id', type: 'integer', nullable: false, key: 'PK' },
      { name: 'product_id', type: 'integer', nullable: false, key: '' },
      { name: 'rating', type: 'integer', nullable: false, key: '' },
    ],
  },
  'ex:upsert-vendas.product_sales': {
    name: 'product_sales',
    schema: 'ex:upsert-vendas',
    rows: 20,
    columns: [
      { name: 'product_id', type: 'integer', nullable: false, key: 'PK, FK → products' },
      { name: 'units', type: 'integer', nullable: false, key: '' },
      { name: 'updated_at', type: 'date', nullable: false, key: '' },
    ],
  },
  'ex:sincronizar-catalogo.feed_books': {
    name: 'feed_books',
    schema: 'ex:sincronizar-catalogo',
    rows: 7,
    columns: [
      { name: 'product_id', type: 'integer', nullable: false, key: 'PK' },
      { name: 'name', type: 'text', nullable: false, key: '' },
      { name: 'category_id', type: 'integer', nullable: false, key: '' },
      { name: 'price', type: 'numeric(10,2)', nullable: false, key: '' },
      { name: 'stock', type: 'integer', nullable: false, key: '' },
    ],
  },
};

export const MODULES = ['Fundamentos de consulta', 'Consultas avançadas', 'Escrita e modelagem', 'Performance'];

export const EXERCISES = [
  {
    id: 'estoque-baixo',
    mod: 0,
    title: 'Estoque baixo',
    concept: 'WHERE e ORDER BY',
    manual: ['c04-3', 'c04-6'],
    summary: '<p>O time de compras quer a lista dos produtos <b>ativos</b> com menos de 20 unidades em estoque, incluindo os que estão zerados. Mostre <code>name</code>, <code>stock</code> e <code>price</code>, do menor estoque para o maior; no empate, por <code>name</code>.</p>',
    cols: ['name', 'stock', 'price'],
    ordered: true,
    hints: [
      'Duas condições no <code>WHERE</code>, ligadas por <code>AND</code>. <code>active</code> já é booleano: <code>WHERE active</code> basta.',
      '“Menos de 20” é <code>stock &lt; 20</code>: 20 fica de fora.',
      'O desempate vai no próprio <code>ORDER BY</code>: <code>ORDER BY stock, name</code>. Sem ele, a ordem entre empatados é a que o plano produzir.',
    ],
    starter: `SELECT name, stock, price
FROM products
-- TODO: só os ativos, com menos de 20 unidades
ORDER BY stock;  -- TODO: e o desempate?
`,
    solution: `SELECT name, stock, price
FROM products
WHERE active
  AND stock < 20
ORDER BY stock, name;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Empate no estoque',
        d: 'Notebook Pro 14 e Sofá 3 lugares passam a ter 5 unidades, empatando com o Notebook Gamer X.',
        setup: 'UPDATE products SET stock = 5 WHERE id IN (1, 22);',
      },
      {
        n: 'Exatamente 20 fica de fora',
        d: 'Notebook Pro 14 com 20 unidades (fora) e Notebook Air 13 com 19 (dentro).',
        setup: 'UPDATE products SET stock = 20 WHERE id = 1; UPDATE products SET stock = 19 WHERE id = 2;',
      },
      {
        n: 'Produto desativado',
        d: 'A Webcam (estoque 0) é desativada.',
        setup: 'UPDATE products SET active = false WHERE id = 7;',
      },
    ],
  },
  {
    id: 'cupom-null',
    mod: 0,
    title: 'Sem o cupom de boas-vindas',
    concept: 'NULL e três valores',
    manual: ['c01-8'],
    summary: '<p>Liste os pedidos <b>pendentes</b> que <b>não</b> usaram o cupom <code>BEMVINDO10</code>, o que inclui os pedidos sem cupom nenhum. Mostre <code>id</code> e <code>coupon</code>, ordenados por <code>id</code>.</p>',
    cols: ['id', 'coupon'],
    ordered: true,
    hints: [
      `Rode <code>SELECT id, coupon FROM orders WHERE status = 'pendente'</code> e conte quantos têm <code>coupon</code> nulo.`,
      `<code>NULL &lt;&gt; 'BEMVINDO10'</code> não é verdadeiro: é <code>NULL</code>, e o <code>WHERE</code> só deixa passar <code>true</code>.`,
      `Use <code>coupon IS DISTINCT FROM 'BEMVINDO10'</code>, que trata <code>NULL</code> como um valor comparável, ou escreva o caso nulo à parte: <code>(coupon IS NULL OR coupon &lt;&gt; 'BEMVINDO10')</code>.`,
    ],
    starter: `SELECT id, coupon
FROM orders
WHERE status = 'pendente'
  AND coupon <> 'BEMVINDO10'   -- parece certo… confira os testes
ORDER BY id;
`,
    solution: `SELECT id, coupon
FROM orders
WHERE status = 'pendente'
  AND coupon IS DISTINCT FROM 'BEMVINDO10'
ORDER BY id;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Nenhum pendente com cupom',
        d: 'Todos os pendentes ficam sem cupom: todos devem aparecer.',
        setup: `UPDATE orders SET coupon = NULL WHERE status = 'pendente';`,
      },
      {
        n: 'Mais um com BEMVINDO10',
        d: 'O pedido 29 passa a usar BEMVINDO10.',
        setup: `UPDATE orders SET coupon = 'BEMVINDO10' WHERE id = 29;`,
      },
      {
        n: 'Todos com cupom',
        d: 'Os pendentes sem cupom passam a usar FRETEGRATIS.',
        setup: `UPDATE orders SET coupon = 'FRETEGRATIS' WHERE status = 'pendente' AND coupon IS NULL;`,
      },
    ],
    traps: [
      {
        on: 'fail',
        re: `(<>|!=)\\s*'BEMVINDO10'|NOT\\s+IN\\s*\\(\\s*'BEMVINDO10'`,
        msg: `<b>Faltam os pedidos sem cupom.</b> Para eles, <code>coupon &lt;&gt; 'BEMVINDO10'</code> é <code>NULL</code> (desconhecido), e o <code>WHERE</code> descarta tudo que não é <code>true</code>. Veja a lógica de três valores no manual.`,
      },
    ],
  },
  {
    id: 'itens-dezembro',
    mod: 0,
    title: 'Itens vendidos em dezembro',
    concept: 'JOIN e intervalo de datas',
    manual: ['c05-1', 'c03-2'],
    summary: '<p>Liste os itens dos pedidos criados em <b>dezembro de 2025</b> (no horário de São Paulo, que é o fuso da sessão). Colunas: <code>order_id</code>, <code>customer</code> (nome do cliente), <code>product</code> (nome do produto) e <code>quantity</code>. Ordene por <code>order_id</code> e depois por <code>product</code>.</p>',
    cols: ['order_id', 'customer', 'product', 'quantity'],
    ordered: true,
    hints: [
      'São quatro tabelas: <code>orders</code> → <code>customers</code> (por <code>customer_id</code>), <code>orders</code> → <code>order_items</code> (por <code>order_id</code>) → <code>products</code> (por <code>product_id</code>).',
      `<code>created_at</code> é <code>timestamptz</code>. <code>BETWEEN '2025-12-01' AND '2025-12-31'</code> para em 31/12 à <b>meia-noite</b>: um pedido às 22h do dia 31 fica de fora.`,
      `Use um intervalo semiaberto: <code>created_at &gt;= '2025-12-01' AND created_at &lt; '2026-01-01'</code>. Ele pega tudo de dezembro, até o último microssegundo, e nada de janeiro. Terminar em <code>'2025-12-31 23:59:59'</code> ainda perde o último segundo.`,
    ],
    starter: `SELECT p.id AS order_id,
       i.product_id,      -- TODO: trocar pelo nome do produto
       i.quantity
FROM orders p
JOIN order_items i ON i.order_id = p.id
-- TODO: juntar clientes e produtos
WHERE p.created_at BETWEEN '2025-12-01' AND '2025-12-31'
ORDER BY order_id;
`,
    solution: `SELECT p.id    AS order_id,
       c.name  AS customer,
       pr.name AS product,
       i.quantity
FROM orders p
JOIN customers c      ON c.id = p.customer_id
JOIN order_items i  ON i.order_id = p.id
JOIN products pr     ON pr.id = i.product_id
WHERE p.created_at >= '2025-12-01'
  AND p.created_at <  '2026-01-01'
ORDER BY order_id, product;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Pedido às 22h de 31/12',
        d: 'O pedido 29 passa para 31/12/2025 às 22h15.',
        setup: `UPDATE orders SET created_at = '2025-12-31 22:15-03' WHERE id = 29;`,
      },
      {
        n: 'Pedido à meia-noite de 1º/1',
        d: 'O pedido 39 passa para 01/01/2026 às 00h00: já é janeiro.',
        setup: `UPDATE orders SET created_at = '2026-01-01 00:00-03' WHERE id = 39;`,
      },
      {
        n: 'Pedido à meia-noite de 1º/12',
        d: 'O pedido 1 passa para 01/12/2025 às 00h00: já é dezembro.',
        setup: `UPDATE orders SET created_at = '2025-12-01 00:00-03' WHERE id = 1;`,
      },
      {
        n: 'Horário em UTC',
        d: 'O pedido 2 passa para 01/12/2025 01h00 UTC, que em São Paulo ainda é 30/11 às 22h.',
        setup: `UPDATE orders SET created_at = '2025-12-01 01:00+00' WHERE id = 2;`,
      },
      {
        n: 'Último meio segundo do ano',
        d: 'O pedido 29 passa para 31/12/2025 às 23:59:59,5: ainda é dezembro.',
        setup: `UPDATE orders SET created_at = '2025-12-31 23:59:59.5-03' WHERE id = 29;`,
      },
    ],
    traps: [
      {
        on: 'fail',
        re: 'BETWEEN',
        msg: `<b>Cuidado com o <code>BETWEEN</code> em <code>timestamptz</code>.</b> A data <code>'2025-12-31'</code> vira <code>2025-12-31 00:00</code>, então o resto do dia 31 fica de fora. Prefira <code>&gt;= início AND &lt; início do mês seguinte</code>.`,
      },
    ],
  },
  {
    id: 'faturamento-categoria',
    mod: 0,
    title: 'Faturamento por categoria',
    concept: 'GROUP BY e HAVING',
    manual: ['c04-4'],
    summary: '<p>Calcule o faturamento por categoria de produto, contando só os pedidos <b>entregues</b>. Faturamento é a soma de <code>quantity * unit_price</code> dos itens. Mostre só as categorias que faturaram <b>mais de R$ 20.000</b>, da maior para a menor. Colunas: <code>category</code> (nome) e <code>revenue</code>.</p>',
    cols: ['category', 'revenue'],
    ordered: true,
    hints: [
      'Junte <code>order_items</code> com <code>orders</code> (para o status), <code>products</code> (para a categoria) e <code>categories</code> (para o nome).',
      'O filtro de status é por linha: vai no <code>WHERE</code>. O filtro do total é por grupo: vai no <code>HAVING</code>, depois do <code>GROUP BY</code>.',
      'No <code>HAVING</code>, repita a expressão agregada: <code>HAVING sum(i.quantity * i.unit_price) &gt; 20000</code>. O alias do <code>SELECT</code> ainda não existe nessa etapa.',
    ],
    starter: `SELECT c.name AS category,
       sum(i.quantity * i.unit_price) AS revenue
FROM order_items i
JOIN products pr  ON pr.id = i.product_id
JOIN categories c ON c.id = pr.category_id
-- TODO: só pedidos entregues
GROUP BY c.name
-- TODO: só categorias acima de R$ 20.000
ORDER BY revenue DESC;
`,
    solution: `SELECT c.name AS category,
       sum(i.quantity * i.unit_price) AS revenue
FROM order_items i
JOIN orders p    ON p.id = i.order_id
JOIN products pr  ON pr.id = i.product_id
JOIN categories c ON c.id = pr.category_id
WHERE p.status = 'entregue'
GROUP BY c.name
HAVING sum(i.quantity * i.unit_price) > 20000
ORDER BY revenue DESC;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Tecnologia cai abaixo do corte',
        d: 'Os pedidos entregues com o livro “Designing Data-Intensive Applications” são cancelados.',
        setup: `UPDATE orders SET status = 'cancelado' WHERE status = 'entregue' AND id IN (SELECT order_id FROM order_items WHERE product_id = 23);`,
      },
      {
        n: 'Ficção passa do corte',
        d: 'Um pedido entregue de 300 exemplares de Fundação (R$ 69,90) soma R$ 20.970 e leva Ficção para a lista.',
        setup: `INSERT INTO orders VALUES (241, 1, '2025-06-01 10:00-03', 'entregue', NULL); INSERT INTO order_items VALUES (241, 28, 300, 69.90);`,
      },
      {
        n: 'Exatamente R$ 20.000 fica de fora',
        d: 'Uma venda entregue de R$ 9.609,88 em Móveis fecha a categoria em R$ 20.000,00 cravados: “mais de” não inclui o próprio valor.',
        setup: `INSERT INTO orders VALUES (241, 1, '2025-06-01 10:00-03', 'entregue', NULL); INSERT INTO order_items VALUES (241, 21, 1, 9609.88);`,
      },
      {
        n: 'Pedidos pendentes não contam',
        d: 'Um pedido pendente enorme de notebooks não muda nada.',
        setup: `INSERT INTO orders VALUES (241, 2, '2025-12-20 10:00-03', 'pendente', NULL); INSERT INTO order_items VALUES (241, 21, 50, 689.00);`,
      },
    ],
  },
  {
    id: 'painel-mensal',
    mod: 0,
    title: 'Painel mensal de pedidos',
    concept: 'FILTER: agregação condicional',
    manual: ['c06-2'],
    summary: '<p>Monte o painel de <b>2025</b>, uma linha por mês com pedidos: <code>month</code> (tipo <code>date</code>, primeiro dia do mês), <code>orders</code> (todos), <code>delivered</code>, <code>canceled</code> e <code>cancellation_rate</code>, o percentual de cancelados sobre o total do mês, com <b>uma casa decimal</b> (3 de 20 dá <code>15.0</code>). Ordene por <code>month</code>.</p>',
    cols: ['month', 'orders', 'delivered', 'canceled', 'cancellation_rate'],
    ordered: true,
    hints: [
      `O código inicial devolve o mesmo número nas três contagens. <code>count(expr)</code> conta as linhas em que <code>expr</code> <b>não é nula</b>, e <code>status = 'cancelado'</code> é <code>true</code> ou <code>false</code>, nunca <code>NULL</code>.`,
      `Cada agregado pode ter o próprio filtro: <code>count(*) FILTER (WHERE status = 'cancelado')</code>. Num mês sem cancelados, ele devolve <code>0</code>.`,
      'Inteiro dividido por inteiro dá inteiro: <code>100 * 4 / 21</code> é <code>19</code>. Force <code>numeric</code> com <code>100.0</code> e arredonde: <code>round(100.0 * canceled / total, 1)</code>, repetindo as expressões agregadas. Para ficar só com 2025, um intervalo semiaberto em <code>created_at</code>.',
    ],
    starter: `SELECT date_trunc('month', created_at)::date AS month,
       count(*) AS orders,
       count(status = 'entregue')  AS delivered,   -- conta o quê, exatamente?
       count(status = 'cancelado') AS canceled
FROM orders
GROUP BY 1
ORDER BY 1;
-- TODO: cancellation_rate com uma casa, e só os pedidos de 2025
`,
    solution: `SELECT date_trunc('month', created_at)::date AS month,
       count(*) AS orders,
       count(*) FILTER (WHERE status = 'entregue')  AS delivered,
       count(*) FILTER (WHERE status = 'cancelado') AS canceled,
       round(100.0 * count(*) FILTER (WHERE status = 'cancelado') / count(*), 1) AS cancellation_rate
FROM orders
WHERE created_at >= '2025-01-01'
  AND created_at <  '2026-01-01'
GROUP BY 1
ORDER BY 1;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Fevereiro inteiro cancelado',
        d: 'Todos os pedidos de fevereiro são cancelados: 0 entregues e taxa 100.0.',
        setup: `UPDATE orders SET status = 'cancelado' WHERE created_at >= '2025-02-01' AND created_at < '2025-03-01';`,
      },
      {
        n: 'Taxa que não é redonda',
        d: 'Mais um cancelamento em maio: 5 de 21 dá 23.8, não 23.',
        setup: `UPDATE orders SET status = 'cancelado' WHERE id = (SELECT min(id) FROM orders WHERE created_at >= '2025-05-01' AND created_at < '2025-06-01' AND status <> 'cancelado');`,
      },
      {
        n: 'Pedidos fora de 2025',
        d: 'Um pedido vai para dezembro de 2024 e outro para janeiro de 2026: os dois meses ficam fora do painel.',
        setup: `UPDATE orders SET created_at = '2024-12-30 10:00-03' WHERE id = 1; UPDATE orders SET created_at = '2026-01-03 10:00-03' WHERE id = 2;`,
      },
      {
        n: 'Último meio segundo do ano',
        d: 'O pedido 29 passa para 31/12/2025 às 23:59:59,5: ainda é dezembro de 2025.',
        setup: `UPDATE orders SET created_at = '2025-12-31 23:59:59.5-03' WHERE id = 29;`,
      },
    ],
    traps: [
      {
        on: 'fail',
        re: 'count\\s*\\(\\s*(\\w+\\.)?status\\s*=',
        msg: `<b><code>count(status = '…')</code> conta todas as linhas.</b> A comparação dá <code>true</code> ou <code>false</code>, e <code>count(expr)</code> só ignora <code>NULL</code>. Filtre o agregado: <code>count(*) FILTER (WHERE status = '…')</code>.`,
      },
    ],
  },
  {
    id: 'pedidos-por-cliente',
    mod: 0,
    title: 'Pedidos por cliente, inclusive zero',
    concept: 'LEFT JOIN e count',
    manual: ['c05-2', 'c06-1'],
    summary: '<p>Para <b>cada cliente</b>, mostre quantos pedidos <b>não cancelados</b> ele fez. Clientes sem nenhum pedido válido aparecem com <code>0</code>. Colunas: <code>customer_id</code>, <code>name</code> e <code>orders</code>.</p>',
    cols: ['customer_id', 'name', 'orders'],
    hints: [
      'Para manter todos os clientes, <code>customers</code> fica à esquerda de um <code>LEFT JOIN</code> com <code>orders</code>.',
      '<code>count(*)</code> conta a linha que o <code>LEFT JOIN</code> cria com <code>NULL</code>s: dá 1 para quem não tem pedido. Conte uma coluna da direita: <code>count(p.id)</code>.',
      `Se o filtro <code>status &lt;&gt; 'cancelado'</code> ficar no <code>WHERE</code>, ele descarta as linhas com <code>p.status</code> nulo e o <code>LEFT JOIN</code> vira um <code>INNER</code>. Coloque a condição no <code>ON</code>.`,
    ],
    starter: `SELECT c.id AS customer_id,
       c.name,
       count(*) AS orders
FROM customers c
JOIN orders p ON p.customer_id = c.id
WHERE p.status <> 'cancelado'
GROUP BY c.id, c.name;
`,
    solution: `SELECT c.id AS customer_id,
       c.name,
       count(p.id) AS orders
FROM customers c
LEFT JOIN orders p
       ON p.customer_id = c.id
      AND p.status <> 'cancelado'
GROUP BY c.id, c.name;
`,
    tests: [
      { n: 'Banco original', d: 'Três clientes (23, 26 e 30) nunca compraram.' },
      {
        n: 'Cliente novo, sem pedidos',
        setup: `INSERT INTO customers (id, name, email, city, state, created_at) VALUES (31, 'Zélia Prado', 'zelia@exemplo.com', 'Santos', 'SP', '2025-10-01');`,
      },
      {
        n: 'Único pedido cancelado',
        d: 'Uma cliente nova cujo único pedido foi cancelado deve aparecer com 0.',
        setup: `INSERT INTO customers (id, name, email, city, state, created_at) VALUES (31, 'Zélia Prado', 'zelia@exemplo.com', 'Santos', 'SP', '2025-10-01'); INSERT INTO orders VALUES (241, 31, '2025-10-02 10:00-03', 'cancelado', NULL);`,
      },
      {
        n: 'Todos os pedidos de um cliente cancelados',
        d: 'Os pedidos do cliente 15 são cancelados.',
        setup: `UPDATE orders SET status = 'cancelado' WHERE customer_id = 15;`,
      },
    ],
    traps: [
      {
        on: 'fail',
        re: 'count\\s*\\(\\s*\\*\\s*\\)',
        msg: '<b><code>count(*)</code> conta linhas, inclusive a que o <code>LEFT JOIN</code> inventa.</b> Para um cliente sem pedidos, essa linha existe (com <code>p.*</code> nulo) e conta 1. Conte uma coluna de <code>orders</code>.',
      },
    ],
  },
  {
    id: 'contagem-dupla',
    mod: 0,
    title: 'Itens e pagamentos por pedido',
    concept: 'Agregação depois de join',
    manual: ['c06-11'],
    summary: '<p>Para cada pedido <b>entregue</b>, mostre <code>order_id</code>, <code>items</code> (soma das quantidades dos itens) e <code>pago</code> (soma dos valores dos pagamentos; <code>0</code> se o pedido não tiver pagamento). O código inicial parece certo à primeira vista. Rode os testes e descubra de onde vêm os números a mais.</p>',
    cols: ['order_id', 'items', 'paid'],
    hints: [
      'Compare <code>pago</code> com o valor em <code>payments</code> para um pedido de três itens: ele aparece três vezes maior. Cada item do pedido repete o pagamento no join.',
      'Juntar dois filhos do mesmo pai (itens e pagamentos) gera itens × pagamentos linhas. <code>count(DISTINCT)</code> conserta contagens, não somas.',
      'Agregue cada filho separadamente, antes do join: uma subconsulta com <code>sum(quantity)</code> por <code>order_id</code>, outra com <code>sum(value)</code>, e junte as duas ao pedido (a de pagamentos com <code>LEFT JOIN</code> e <code>coalesce</code>).',
    ],
    starter: `SELECT p.id AS order_id,
       sum(i.quantity) AS items,
       sum(pg.value)     AS paid
FROM orders p
JOIN order_items i ON i.order_id = p.id
JOIN payments pg  ON pg.order_id = p.id
WHERE p.status = 'entregue'
GROUP BY p.id;
`,
    solution: `SELECT p.id AS order_id,
       i.items,
       coalesce(pg.paid, 0) AS paid
FROM orders p
JOIN (SELECT order_id, sum(quantity) AS items
      FROM order_items GROUP BY order_id) i ON i.order_id = p.id
LEFT JOIN (SELECT order_id, sum(value) AS paid
           FROM payments GROUP BY order_id) pg ON pg.order_id = p.id
WHERE p.status = 'entregue';
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Pagamento em duas partes',
        d: 'O pedido 1 passa a ter dois pagamentos, cada um com metade do valor.',
        setup: `UPDATE payments SET value = round(value / 2, 2) WHERE order_id = 1; INSERT INTO payments SELECT 1001, 1, 'pix', value, paid_at FROM payments WHERE order_id = 1;`,
      },
      {
        n: 'Três parcelas num pedido de vários itens',
        d: 'O pedido 3 (vários itens) passa a ter três pagamentos.',
        setup: `INSERT INTO payments SELECT 1001 + k, 3, 'cartao', 10.00, paid_at FROM payments, generate_series(1, 2) k WHERE order_id = 3;`,
      },
      {
        n: 'Pedido sem pagamento registrado',
        d: 'O pagamento do pedido 2 é apagado: ele aparece com pago = 0.',
        setup: 'DELETE FROM payments WHERE order_id = 2;',
      },
    ],
    traps: [
      {
        on: 'fail',
        re: 'JOIN\\s+order_items[\\s\\S]*JOIN\\s+payments|JOIN\\s+payments[\\s\\S]*JOIN\\s+order_items',
        msg: '<b>Contagem dupla.</b> Itens e pagamentos são dois filhos do mesmo pedido: o join produz itens × pagamentos linhas, e as duas somas ficam multiplicadas. Agregue cada um antes de juntar.',
      },
    ],
  },
  {
    id: 'nunca-indicaram',
    mod: 0,
    title: 'Compraram, mas nunca indicaram',
    concept: 'Semi-join e anti-join',
    manual: ['c05-6', 'c13-4'],
    summary: '<p>Liste os clientes que fizeram pelo menos um pedido <b>não cancelado</b> e que <b>nunca indicaram</b> ninguém (nenhum cliente tem <code>referred_by</code> apontando para eles). Colunas: <code>id</code> e <code>name</code>, ordenados por <code>id</code>.</p>',
    cols: ['id', 'name'],
    ordered: true,
    hints: [
      'São duas perguntas de existência: “existe pedido válido dele?” (semi-join) e “não existe cliente indicado por ele?” (anti-join). Nenhuma das duas precisa de colunas da outra tabela.',
      'Rode o código inicial: zero linhas em quase todos os testes. <code>referred_by</code> tem valores nulos, e <code>x NOT IN (…, NULL)</code> nunca é verdadeiro. Repare no único teste que passa: é o cenário sem nenhum <code>NULL</code> na coluna.',
      'Troque o <code>NOT IN</code> por <code>NOT EXISTS (SELECT 1 FROM customers x WHERE x.referred_by = c.id)</code>, que não tropeça em <code>NULL</code>.',
    ],
    starter: `SELECT c.id, c.name
FROM customers c
WHERE EXISTS (SELECT 1 FROM orders p
              WHERE p.customer_id = c.id AND p.status <> 'cancelado')
  AND c.id NOT IN (SELECT referred_by FROM customers)
ORDER BY c.id;
`,
    solution: `SELECT c.id, c.name
FROM customers c
WHERE EXISTS (SELECT 1 FROM orders p
              WHERE p.customer_id = c.id AND p.status <> 'cancelado')
  AND NOT EXISTS (SELECT 1 FROM customers x
                  WHERE x.referred_by = c.id)
ORDER BY c.id;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Cecília indica alguém',
        d: 'O cliente 30 passa a ser indicado pela 29.',
        setup: 'UPDATE customers SET referred_by = 29 WHERE id = 30;',
      },
      {
        n: 'Cliente novo, sem pedidos',
        d: 'Não indicou ninguém, mas também não comprou: fica de fora.',
        setup: `INSERT INTO customers (id, name, email, city, state, created_at) VALUES (31, 'Zélia Prado', 'zelia@exemplo.com', 'Santos', 'SP', '2025-10-01');`,
      },
      {
        n: 'Coluna sem nenhum NULL',
        d: 'Todo cliente sem indicador passa a ser indicado pela Ana (1), e a Ana pelo Bruno (2). Sem NULL na coluna, até o NOT IN acerta: é a prova de que o problema era o NULL.',
        setup: 'UPDATE customers SET referred_by = 1 WHERE referred_by IS NULL AND id <> 1; UPDATE customers SET referred_by = 2 WHERE id = 1;',
      },
      {
        n: 'Só pedidos cancelados',
        d: 'Os pedidos do cliente 8 são cancelados: ele sai da lista.',
        setup: `UPDATE orders SET status = 'cancelado' WHERE customer_id = 8;`,
      },
    ],
    traps: [
      {
        on: 'fail',
        re: 'NOT\\s+IN\\s*\\(\\s*SELECT',
        msg: '<b><code>NOT IN</code> com <code>NULL</code> na subconsulta.</b> <code>id NOT IN (2, 5, NULL)</code> vira <code>id &lt;&gt; 2 AND id &lt;&gt; 5 AND id &lt;&gt; NULL</code>, e o último termo é sempre desconhecido. Use <code>NOT EXISTS</code>.',
      },
    ],
  },
  {
    id: 'ultima-avaliacao',
    mod: 0,
    title: 'A avaliação mais recente de cada produto',
    concept: 'DISTINCT ON',
    manual: ['c04-5'],
    summary: '<p>Para cada produto que já foi avaliado, mostre só a avaliação <b>mais recente</b>: <code>product_id</code>, <code>rating</code>, <code>created_at</code> e <code>customer_id</code>. Se duas avaliações do mesmo produto tiverem a mesma data, vale a de maior <code>id</code>. Ordene por <code>product_id</code>.</p>',
    cols: ['product_id', 'rating', 'created_at', 'customer_id'],
    ordered: true,
    hints: [
      '<code>SELECT DISTINCT</code> remove linhas <b>inteiras</b> repetidas. Como cada avaliação tem cliente e data próprios, nada é removido.',
      '<code>SELECT DISTINCT ON (product_id) …</code> fica com a <b>primeira</b> linha de cada produto, e quem decide qual é a primeira é o <code>ORDER BY</code>, que precisa começar por <code>product_id</code>.',
      '<code>ORDER BY product_id, created_at DESC, id DESC</code>: dentro de cada produto, a mais recente vem primeiro, e o <code>id</code> desempata. A alternativa portável é <code>row_number() OVER (PARTITION BY product_id ORDER BY created_at DESC, id DESC)</code> numa subconsulta, filtrando <code>= 1</code> por fora.',
    ],
    starter: `SELECT DISTINCT product_id, rating, created_at, customer_id
FROM reviews
ORDER BY product_id;
-- DISTINCT tira linhas idênticas; aqui é UMA linha por produto
`,
    solution: `SELECT DISTINCT ON (product_id)
       product_id, rating, created_at, customer_id
FROM reviews
ORDER BY product_id, created_at DESC, id DESC;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Empate na data',
        d: 'O cliente 30 avalia a Cafeteira (15) com nota 1, na mesma data da avaliação mais recente dela. A nova tem id maior e é a que vale.',
        setup: `INSERT INTO reviews SELECT 129, 15, 30, 1, 'Não recomendo.', max(created_at) FROM reviews WHERE product_id = 15;`,
      },
      {
        n: 'Todas na mesma data',
        d: 'Todas as avaliações passam para 30/11/2025: em cada produto, só o id decide qual vale.',
        setup: `UPDATE reviews SET created_at = '2025-11-30';`,
      },
      {
        n: 'Primeira avaliação de um produto',
        d: 'O Sofá (22), que nunca tinha sido avaliado, ganha uma avaliação.',
        setup: `INSERT INTO reviews VALUES (129, 22, 30, 4, 'Muito bom.', '2025-11-20');`,
      },
      {
        n: 'A mais recente é apagada',
        d: 'A avaliação mais recente da Webcam (7) é apagada: passa a valer a anterior.',
        setup: 'DELETE FROM reviews WHERE id = (SELECT id FROM reviews WHERE product_id = 7 ORDER BY created_at DESC, id DESC LIMIT 1);',
      },
    ],
    traps: [
      {
        on: 'fail',
        re: 'max\\s*\\(\\s*(\\w+\\.)?(created_at|rating)',
        msg: '<b><code>max()</code> de cada coluna mistura linhas.</b> <code>max(created_at)</code> e <code>max(rating)</code> podem vir de avaliações diferentes. O que se quer é a linha inteira da avaliação mais recente: <code>DISTINCT ON</code> ou <code>row_number()</code>.',
      },
    ],
  },
  {
    id: 'acima-da-media',
    mod: 1,
    title: 'Acima da média da categoria',
    concept: 'Subconsulta correlacionada',
    manual: ['c07-1', 'c07-2'],
    summary: '<p>Liste os produtos cujo preço está <b>acima da média de preço da própria categoria</b> (contando todos os produtos da categoria, ativos ou não). Colunas: <code>name</code>, <code>category_id</code>, <code>price</code> e <code>category_avg</code> (arredondada a 2 casas).</p>',
    cols: ['name', 'category_id', 'price', 'category_avg'],
    hints: [
      'A média muda de produto para produto, porque depende da categoria da linha. É uma subconsulta que olha para fora: <code>WHERE x.category_id = p.category_id</code>.',
      'Uma subconsulta escalar pode aparecer no <code>WHERE</code> e no <code>SELECT</code>: <code>(SELECT avg(x.price) FROM products x WHERE x.category_id = p.category_id)</code>.',
      'Arredonde só na exibição: <code>round(…, 2) AS category_avg</code>. Compare o preço com a média sem arredondar.',
    ],
    starter: `SELECT p.name, p.category_id, p.price
FROM products p
WHERE p.price > (SELECT avg(price) FROM products);  -- média de quem?
`,
    solution: `SELECT p.name, p.category_id, p.price,
       round((SELECT avg(x.price) FROM products x
              WHERE x.category_id = p.category_id), 2) AS category_avg
FROM products p
WHERE p.price > (SELECT avg(x.price) FROM products x
                 WHERE x.category_id = p.category_id);
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Um fone caro em Áudio',
        d: 'Entra um fone de R$ 2.999 na categoria 6, puxando a média para cima.',
        setup: `INSERT INTO products VALUES (35, 'Fone Studio Pro', 6, 2999.00, 10, true, '{"brand": "Sonora"}', '{premium}');`,
      },
      {
        n: 'Notebooks iguais',
        d: 'Os três notebooks passam a custar o mesmo: nenhum fica acima da média.',
        setup: 'UPDATE products SET price = 7000 WHERE category_id = 3;',
      },
    ],
  },
  {
    id: 'acima-do-ticket',
    mod: 1,
    title: 'Clientes acima do gasto médio',
    concept: 'CTEs com WITH',
    manual: ['c07-5'],
    summary: '<p>O <b>gasto</b> de um cliente é a soma de <code>quantity * unit_price</code> dos itens dos seus pedidos <b>entregues</b>. Liste os clientes com gasto <b>maior que a média dos gastos</b> (a média entre os clientes que têm algum pedido entregue). Colunas: <code>customer_id</code>, <code>name</code> e <code>spent</code>, do maior gasto para o menor.</p>',
    cols: ['customer_id', 'name', 'spent'],
    ordered: true,
    hints: [
      'São dois passos: o gasto por cliente, e a média desses gastos. Dê um nome ao primeiro com <code>WITH spent AS (…)</code>.',
      'A média é sobre os gastos por cliente, não sobre os itens: <code>SELECT avg(spent) FROM spent</code>. A média dos itens dá outro número.',
      'Junte o CTE a <code>customers</code> para o nome e compare com a média numa subconsulta escalar: <code>WHERE g.spent &gt; (SELECT avg(spent) FROM spent)</code>.',
    ],
    starter: `WITH spent AS (
  SELECT p.customer_id,
         sum(i.quantity * i.unit_price) AS spent
  FROM orders p
  JOIN order_items i ON i.order_id = p.id
  WHERE p.status = 'entregue'
  GROUP BY p.customer_id
)
SELECT g.customer_id, g.spent
FROM spent g
-- TODO: nome do cliente e o filtro pela média
ORDER BY g.spent DESC;
`,
    solution: `WITH spent AS (
  SELECT p.customer_id,
         sum(i.quantity * i.unit_price) AS spent
  FROM orders p
  JOIN order_items i ON i.order_id = p.id
  WHERE p.status = 'entregue'
  GROUP BY p.customer_id
)
SELECT g.customer_id, c.name, g.spent
FROM spent g
JOIN customers c ON c.id = g.customer_id
WHERE g.spent > (SELECT avg(spent) FROM spent)
ORDER BY g.spent DESC;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Uma compra enorme',
        d: 'O cliente 30, que nunca comprou, leva 10 Notebooks Gamer X: a média sobe.',
        setup: `INSERT INTO orders VALUES (241, 30, '2025-07-01 10:00-03', 'entregue', NULL); INSERT INTO order_items VALUES (241, 3, 10, 10999.00);`,
      },
      {
        n: 'O maior cliente cancela tudo',
        d: 'Os pedidos do cliente com maior gasto viram cancelados.',
        setup: `UPDATE orders SET status = 'cancelado' WHERE customer_id = (SELECT p.customer_id FROM orders p JOIN order_items i ON i.order_id = p.id WHERE p.status = 'entregue' GROUP BY 1 ORDER BY sum(i.quantity * i.unit_price) DESC LIMIT 1);`,
      },
    ],
  },
  {
    id: 'top-vendidos',
    mod: 1,
    title: 'Os mais vendidos de cada categoria',
    concept: 'Ranking com window functions',
    manual: ['c08-2', 'c08-6'],
    summary: '<p>Para cada categoria, ranqueie os produtos pela quantidade vendida (soma de <code>quantity</code> nos pedidos <b>não cancelados</b>) e mostre os que ficam até a <b>2ª posição olímpica</b>: empatados recebem a mesma posição, e a seguinte pula. Produtos sem venda não entram. Colunas: <code>category_id</code>, <code>product</code>, <code>sold</code> e <code>position</code>. Ordene por <code>category_id</code>, <code>position</code> e <code>product</code>.</p>',
    cols: ['category_id', 'product', 'sold', 'position'],
    ordered: true,
    hints: [
      'Primeiro agregue (vendidos por produto), depois ranqueie. A window function roda depois do <code>GROUP BY</code>, então dá para usar <code>sum(...)</code> dentro do <code>OVER</code>.',
      '“Posição olímpica” é <code>rank()</code>; <code>row_number()</code> corta empatados e <code>dense_rank()</code> não pula posições. A janela: <code>OVER (PARTITION BY category_id ORDER BY sum(i.quantity) DESC)</code>.',
      'O filtro <code>position &lt;= 2</code> não pode ir no <code>WHERE</code> da mesma consulta (as janelas são calculadas depois dele). Use uma subconsulta ou CTE e filtre por fora.',
    ],
    starter: `SELECT pr.category_id,
       pr.name AS product,
       sum(i.quantity) AS sold,
       row_number() OVER (PARTITION BY pr.category_id
                          ORDER BY sum(i.quantity) DESC) AS position
FROM order_items i
JOIN orders p   ON p.id = i.order_id
JOIN products pr ON pr.id = i.product_id
WHERE p.status <> 'cancelado'
GROUP BY pr.category_id, pr.name
ORDER BY category_id, position, product;
-- TODO: só até a 2ª posição, e com empates tratados como pede o enunciado
`,
    solution: `WITH sales AS (
  SELECT pr.category_id,
         pr.name AS product,
         sum(i.quantity) AS sold,
         rank() OVER (PARTITION BY pr.category_id
                      ORDER BY sum(i.quantity) DESC) AS position
  FROM order_items i
  JOIN orders p   ON p.id = i.order_id
  JOIN products pr ON pr.id = i.product_id
  WHERE p.status <> 'cancelado'
  GROUP BY pr.category_id, pr.name
)
SELECT category_id, product, sold, position
FROM sales
WHERE position <= 2
ORDER BY category_id, position, product;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Empate no 1º lugar',
        d: 'O Notebook Air 13 vende mais 6 unidades e empata com o Pro 14 no topo: o Gamer X fica em 3º e sai.',
        setup: `INSERT INTO orders VALUES (241, 1, '2025-06-01 10:00-03', 'entregue', NULL); INSERT INTO order_items VALUES (241, 2, 6, 5499.00);`,
      },
      {
        n: 'Empate no 2º lugar',
        d: 'A Caixa de som portátil vende mais 12 unidades e empata com o Fone com fio em 2º.',
        setup: `INSERT INTO orders VALUES (241, 1, '2025-06-01 10:00-03', 'entregue', NULL); INSERT INTO order_items VALUES (241, 13, 12, 549.00);`,
      },
      {
        n: 'Venda cancelada não conta',
        d: 'Os pedidos com Capa protetora são cancelados.',
        setup: `UPDATE orders SET status = 'cancelado' WHERE id IN (SELECT order_id FROM order_items WHERE product_id = 11);`,
      },
    ],
  },
  {
    id: 'receita-mensal',
    mod: 1,
    title: 'Receita mensal acumulada',
    concept: 'lag, soma acumulada e lacunas',
    manual: ['c08-3', 'c05-9'],
    summary: '<p>Monte o relatório mensal de <b>2025</b>, com os doze meses, de janeiro a dezembro. Receita é a soma de <code>quantity * unit_price</code> dos pedidos <b>não cancelados</b> criados no mês. Colunas: <code>month</code> (tipo <code>date</code>, primeiro dia do mês), <code>revenue</code> (<code>0</code> num mês sem vendas), <code>running</code> (soma da receita desde janeiro) e <code>change</code> (receita menos a do mês anterior; nula em janeiro). Ordene por <code>month</code>.</p>',
    cols: ['month', 'revenue', 'running', 'change'],
    ordered: true,
    hints: [
      `Agrupe por <code>date_trunc('month', created_at)::date</code>. Para garantir os doze meses, gere-os com <code>generate_series(date '2025-01-01', date '2025-12-01', interval '1 month')</code> e faça <code>LEFT JOIN</code> com a receita.`,
      'A soma acumulada é <code>sum(revenue) OVER (ORDER BY month)</code>. A variação usa <code>lag(revenue) OVER (ORDER BY month)</code>, que é nulo na primeira linha.',
      'Use <code>coalesce(r.revenue, 0)</code> antes de aplicar as janelas, senão um mês sem vendas tem variação nula e quebra a conta do mês seguinte.',
    ],
    starter: `SELECT date_trunc('month', p.created_at)::date AS month,
       sum(i.quantity * i.unit_price) AS revenue
FROM orders p
JOIN order_items i ON i.order_id = p.id
WHERE p.status <> 'cancelado'
GROUP BY 1
ORDER BY 1;
-- TODO: acumulada, variacao, só 2025 e meses sem venda com 0
`,
    solution: `WITH months AS (
  SELECT m::date AS month
  FROM generate_series(date '2025-01-01', date '2025-12-01', interval '1 month') AS m
), revenue AS (
  SELECT date_trunc('month', p.created_at)::date AS month,
         sum(i.quantity * i.unit_price) AS revenue
  FROM orders p
  JOIN order_items i ON i.order_id = p.id
  WHERE p.status <> 'cancelado'
  GROUP BY 1
), base AS (
  SELECT m.month, coalesce(r.revenue, 0) AS revenue
  FROM months m
  LEFT JOIN revenue r USING (month)
)
SELECT month, revenue,
       sum(revenue) OVER (ORDER BY month) AS running,
       revenue - lag(revenue) OVER (ORDER BY month) AS change
FROM base
ORDER BY month;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Março sem vendas',
        d: 'Todos os pedidos de março de 2025 são cancelados.',
        setup: `UPDATE orders SET status = 'cancelado' WHERE created_at >= '2025-03-01' AND created_at < '2025-04-01';`,
      },
      {
        n: 'Pedidos fora de 2025',
        d: 'Um pedido vai para dezembro de 2024 e outro para janeiro de 2026: nenhum dos dois entra.',
        setup: `UPDATE orders SET created_at = '2024-12-31 10:00-03' WHERE id = 1; UPDATE orders SET created_at = '2026-01-05 10:00-03' WHERE id = 2;`,
      },
      {
        n: 'Último meio segundo do ano',
        d: 'O pedido 29 passa para 31/12/2025 às 23:59:59,5: ainda é dezembro de 2025.',
        setup: `UPDATE orders SET created_at = '2025-12-31 23:59:59.5-03' WHERE id = 29;`,
      },
      {
        n: 'Janeiro sem vendas',
        d: 'O primeiro mês fica zerado.',
        setup: `UPDATE orders SET status = 'cancelado' WHERE created_at < '2025-02-01';`,
      },
    ],
  },
  {
    id: 'janela-7-dias',
    mod: 1,
    title: 'Receita dos últimos 7 dias',
    concept: 'Frames: ROWS e RANGE',
    manual: ['c08-4'],
    summary: '<p>Para cada dia com venda (pedidos <b>não cancelados</b>), mostre <code>day</code> (tipo <code>date</code>), <code>revenue</code> (soma de <code>quantity * unit_price</code> do dia) e <code>revenue_7d</code>: a receita da semana corrida que termina naquele dia, ou seja, do próprio dia e dos <b>6 dias de calendário</b> anteriores. Muitos dias não têm venda nenhuma. Ordene por <code>day</code>.</p>',
    cols: ['day', 'revenue', 'revenue_7d'],
    ordered: true,
    hints: [
      'Compare duas linhas vizinhas do resultado do código inicial: se entre elas há um buraco de vários dias, a soma ainda está pegando vendas de semanas atrás.',
      '<code>ROWS 6 PRECEDING</code> conta <b>linhas</b>: as 6 linhas anteriores, estejam a 6 dias ou a 3 semanas de distância. <code>RANGE</code> mede a distância no <b>valor</b> da coluna do <code>ORDER BY</code>.',
      `Com uma coluna <code>date</code> no <code>ORDER BY</code>, o deslocamento do <code>RANGE</code> é um intervalo: <code>sum(revenue) OVER (ORDER BY day RANGE BETWEEN interval '6 days' PRECEDING AND CURRENT ROW)</code>.`,
    ],
    starter: `WITH daily AS (
  SELECT p.created_at::date AS day,
         sum(i.quantity * i.unit_price) AS revenue
  FROM orders p
  JOIN order_items i ON i.order_id = p.id
  WHERE p.status <> 'cancelado'
  GROUP BY 1
)
SELECT day, revenue,
       sum(revenue) OVER (ORDER BY day
                          ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS revenue_7d
FROM daily
ORDER BY day;
-- 6 PRECEDING: seis linhas ou seis dias?
`,
    solution: `WITH daily AS (
  SELECT p.created_at::date AS day,
         sum(i.quantity * i.unit_price) AS revenue
  FROM orders p
  JOIN order_items i ON i.order_id = p.id
  WHERE p.status <> 'cancelado'
  GROUP BY 1
)
SELECT day, revenue,
       sum(revenue) OVER (ORDER BY day
                          RANGE BETWEEN interval '6 days' PRECEDING AND CURRENT ROW) AS revenue_7d
FROM daily
ORDER BY day;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Duas semanas sem vendas',
        d: 'Os pedidos de 10 a 23 de março são cancelados: no dia 25, a janela só enxerga o próprio dia.',
        setup: `UPDATE orders SET status = 'cancelado' WHERE created_at >= '2025-03-10' AND created_at < '2025-03-24';`,
      },
      {
        n: 'Dois pedidos no mesmo dia',
        d: 'O pedido 2 passa para o mesmo dia do pedido 1: continua sendo uma linha por dia.',
        setup: `UPDATE orders SET created_at = (SELECT created_at FROM orders WHERE id = 1) + interval '2 hours' WHERE id = 2;`,
      },
      {
        n: 'Sete dias seguidos de venda',
        d: 'Sete pedidos novos, um por dia, de 1º a 7 de janeiro de 2026: no dia 7, a janela pega exatamente os sete.',
        setup: `INSERT INTO orders SELECT 240 + g, 1, timestamptz '2026-01-01 10:00-03' + (g - 1) * interval '1 day', 'entregue', NULL FROM generate_series(1, 7) g; INSERT INTO order_items SELECT 240 + g, 4, g, 100.00 FROM generate_series(1, 7) g;`,
      },
    ],
    traps: [
      {
        on: 'fail',
        re: 'ROWS\\s+(BETWEEN\\s+)?6\\s+PRECEDING',
        msg: '<b><code>ROWS</code> conta linhas, não dias.</b> Como há dias sem venda, seis linhas para trás podem ser três semanas. Para uma janela medida em dias de calendário, use <code>RANGE</code> com um intervalo.',
      },
    ],
  },
  {
    id: 'subtotais',
    mod: 1,
    title: 'Subtotais por UF e total geral',
    concept: 'ROLLUP e GROUPING',
    manual: ['c06-4'],
    summary: `<p>Monte o relatório de pedidos <b>não cancelados</b> por UF do cliente e status, com três níveis na mesma consulta:</p><ul><li><b>detalhe</b>: <code>state</code>, <code>status</code> e <code>orders</code>;</li><li><b>subtotal de cada UF</b>: a mesma <code>state</code>, com <code>status = 'TOTAL'</code>;</li><li><b>total geral</b>: uma linha com <code>state = 'TOTAL'</code> e <code>status = 'TOTAL'</code>.</li></ul><p>Uma cliente não tem UF cadastrada: os pedidos dela formam um grupo com <code>state</code> <b>nula</b>, que tem detalhe e subtotal como qualquer outro e não pode ser confundido com o total geral.</p>`,
    cols: ['state', 'status', 'orders'],
    hints: [
      '<code>GROUP BY ROLLUP (c.state, p.status)</code> calcula de uma vez os três níveis: <code>(state, status)</code>, <code>(state)</code> e <code>()</code>. Nas linhas de subtotal, as colunas que ficaram de fora saem como <code>NULL</code>.',
      `Trocar esse <code>NULL</code> por <code>'TOTAL'</code> com <code>coalesce(c.state, 'TOTAL')</code> também renomeia a UF nula <b>do dado</b>. Para saber se o <code>NULL</code> veio do subtotal, use <code>GROUPING(c.state)</code>: vale 1 quando a coluna foi agregada naquela linha.`,
      `<code>CASE WHEN GROUPING(c.state) = 1 THEN 'TOTAL' ELSE c.state END AS state</code>, e o mesmo para <code>p.status</code>.`,
    ],
    starter: `SELECT c.state, p.status, count(*) AS orders
FROM orders p
JOIN customers c ON c.id = p.customer_id
WHERE p.status <> 'cancelado'
GROUP BY c.state, p.status;
-- TODO: subtotal por UF e total geral, com 'TOTAL' nas linhas de total
`,
    solution: `SELECT CASE WHEN GROUPING(c.state) = 1 THEN 'TOTAL' ELSE c.state END         AS state,
       CASE WHEN GROUPING(p.status) = 1 THEN 'TOTAL' ELSE p.status END AS status,
       count(*) AS orders
FROM orders p
JOIN customers c ON c.id = p.customer_id
WHERE p.status <> 'cancelado'
GROUP BY ROLLUP (c.state, p.status);
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Mais uma cliente sem UF',
        d: 'A Elisa (5) também fica sem UF: os pedidos dela se somam ao grupo de state nulo.',
        setup: 'UPDATE customers SET state = NULL WHERE id = 5;',
      },
      {
        n: 'Todos de São Paulo',
        d: 'Todos os clientes passam a ser de SP: sobram o detalhe de SP, o subtotal de SP e o total geral.',
        setup: `UPDATE customers SET state = 'SP';`,
      },
      {
        n: 'Cancelados não contam',
        d: 'Os pedidos do cliente 16 (AM) são cancelados: o Amazonas some do relatório.',
        setup: `UPDATE orders SET status = 'cancelado' WHERE customer_id = 16;`,
      },
    ],
    traps: [
      {
        on: 'fail',
        re: 'coalesce\\s*\\(\\s*(\\w+\\.)?state',
        msg: `<b><code>NULL</code> do dado ou <code>NULL</code> do subtotal?</b> <code>coalesce(state, 'TOTAL')</code> não distingue a UF que falta no cadastro da UF que o <code>ROLLUP</code> agregou. <code>GROUPING(state)</code> distingue.`,
      },
    ],
  },
  {
    id: 'organograma',
    mod: 1,
    title: 'Organograma',
    concept: 'CTE recursiva',
    manual: ['c07-6'],
    summary: `<p>A tabela <code>employees</code> guarda a hierarquia em <code>manager_id</code>. Para cada funcionário, mostre <code>id</code>, <code>name</code>, <code>level</code> (a CEO é o nível 1) e <code>path</code>: os nomes de cima para baixo, separados por <code>' &gt; '</code> (por exemplo, <code>Helena Prado &gt; Milestones Tavares</code>). Ordene por <code>path</code>.</p>`,
    cols: ['id', 'name', 'level', 'path'],
    ordered: true,
    hints: [
      'O termo âncora é quem não tem gerente: <code>WHERE manager_id IS NULL</code>, com <code>level = 1</code> e <code>path = name</code>.',
      `O termo recursivo junta a tabela com o próprio CTE: <code>JOIN org_chart o ON f.manager_id = o.id</code>, somando 1 ao nível e concatenando <code>o.path || ' &gt; ' || f.name</code>.`,
      'O tipo da coluna vem do âncora. Se o âncora for <code>name</code> (<code>text</code>) e o recursivo também <code>text</code>, tudo bem; com <code>varchar</code> de tamanho fixo, faça o cast para <code>text</code>.',
    ],
    starter: `WITH RECURSIVE org_chart AS (
  -- âncora: a CEO
  SELECT id, name, 1 AS level, name AS path
  FROM employees
  WHERE manager_id IS NULL
  -- TODO: UNION ALL com o termo recursivo
)
SELECT id, name, level, path
FROM org_chart
ORDER BY path;
`,
    solution: `WITH RECURSIVE org_chart AS (
  SELECT id, name, 1 AS level, name AS path
  FROM employees
  WHERE manager_id IS NULL
  UNION ALL
  SELECT f.id, f.name, o.level + 1, o.path || ' > ' || f.name
  FROM employees f
  JOIN org_chart o ON f.manager_id = o.id
)
SELECT id, name, level, path
FROM org_chart
ORDER BY path;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Estagiário do estagiário',
        d: 'Entra um funcionário subordinado ao Mateus (20), no nível mais fundo.',
        setup: `INSERT INTO employees VALUES (21, 'Nina Lopes', 'Estagiária', 'Tecnologia', 20, 2200, '2025-06-02');`,
      },
      {
        n: 'Reorganização',
        d: 'O Paulo (4) passa a responder direto à CEO: toda a equipe dele sobe um nível.',
        setup: 'UPDATE employees SET manager_id = 1 WHERE id = 4;',
      },
    ],
  },
  {
    id: 'cadeia-indicacoes',
    mod: 1,
    title: 'Cadeia de indicações',
    concept: 'Recursão com ciclos',
    manual: ['c07-7'],
    summary: '<p>Liste quem está <b>acima do Xavier</b> (cliente 24) na cadeia de indicações: quem o indicou (<code>distance = 1</code>), quem indicou essa pessoa (<code>2</code>), e assim por diante. Os dados podem ter <b>ciclos</b>: cada cliente aparece uma vez só, na menor distância, e a consulta precisa terminar. Colunas: <code>customer_id</code>, <code>name</code> e <code>distance</code>, ordenados por <code>distance</code>.</p>',
    cols: ['customer_id', 'name', 'distance'],
    ordered: true,
    hints: [
      'O código inicial funciona no banco original. Rode os testes: no cenário com ciclo, a recursão nunca acaba e o playground interrompe a consulta.',
      'Guarde o caminho percorrido num array e pare quando o próximo cliente já estiver nele: <code>WHERE NOT c.id = ANY(s.path)</code>. Ou use a cláusula <code>CYCLE customer_id SET in_cycle USING path</code> e filtre <code>NOT in_cycle</code> no final.',
      'Com <code>CYCLE</code>, a linha que fecha o ciclo ainda é gerada (com <code>in_cycle = true</code>), mas a recursão para nela. Por isso o filtro vai na consulta de fora.',
    ],
    starter: `WITH RECURSIVE ancestors_up AS (
  SELECT c.id AS customer_id, c.name, c.referred_by, 1 AS distance
  FROM customers c
  WHERE c.id = (SELECT referred_by FROM customers WHERE id = 24)
  UNION ALL
  SELECT c.id, c.name, c.referred_by, a.distance + 1
  FROM customers c
  JOIN ancestors_up a ON c.id = a.referred_by
)
SELECT customer_id, name, distance
FROM ancestors_up
ORDER BY distance;
`,
    solution: `WITH RECURSIVE ancestors_up AS (
  SELECT c.id AS customer_id, c.name, c.referred_by, 1 AS distance
  FROM customers c
  WHERE c.id = (SELECT referred_by FROM customers WHERE id = 24)
  UNION ALL
  SELECT c.id, c.name, c.referred_by, a.distance + 1
  FROM customers c
  JOIN ancestors_up a ON c.id = a.referred_by
) CYCLE customer_id SET in_cycle USING path
SELECT customer_id, name, distance
FROM ancestors_up
WHERE NOT in_cycle
ORDER BY distance;
`,
    tests: [
      { n: 'Banco original', d: 'Xavier ← Sofia ← Diego ← Bruno ← Ana.' },
      {
        n: 'Cadeia com todos os clientes',
        d: 'A Ana (1) passa a ser indicada pela Carla (3), a Carla pela Elisa (5) e assim por diante, até o Davi (30): os outros 29 clientes ficam acima do Xavier.',
        setup: 'UPDATE customers c SET referred_by = o.ancestors_up FROM (SELECT id, lead(id) OVER (ORDER BY id) AS ancestors_up FROM customers WHERE id NOT IN (2, 4, 19, 24)) o WHERE o.id = c.id;',
      },
      {
        n: 'Ciclo na cadeia',
        d: 'A Ana (1), topo da cadeia, passa a ser indicada pela Sofia (19): 19 → 4 → 2 → 1 → 19 → …',
        setup: 'UPDATE customers SET referred_by = 19 WHERE id = 1;',
      },
      {
        n: 'Ciclo de dois',
        d: 'Bruno (2) e Diego (4) indicam um ao outro.',
        setup: 'UPDATE customers SET referred_by = 4 WHERE id = 2;',
      },
      {
        n: 'Xavier sem indicador',
        d: 'Ninguém acima dele: resultado vazio.',
        setup: 'UPDATE customers SET referred_by = NULL WHERE id = 24;',
      },
    ],
    traps: [
      {
        on: 'timeout',
        msg: '<b>A recursão não terminou.</b> Com um ciclo nos dados, o termo recursivo sempre acha uma próxima linha. <code>UNION</code> no lugar de <code>UNION ALL</code> não resolve, porque a <code>distance</code> muda a cada volta. Detecte o ciclo: um array com o caminho ou a cláusula <code>CYCLE</code>.',
      },
    ],
    limit: 3500,
  },
  {
    id: 'ultimos-pedidos',
    mod: 1,
    title: 'Os 2 pedidos mais recentes',
    concept: 'LATERAL',
    manual: ['c05-8'],
    summary: '<p>Para cada cliente com pedidos, mostre os <b>2 pedidos mais recentes</b> (qualquer status), com o valor total dos itens de cada pedido, somando quantidade × preço unitário, ou zero se não houver itens. Colunas: <code>customer_id</code>, <code>order_id</code>, <code>created_at</code> e <code>total</code>. Ordene por <code>customer_id</code> e, dentro dele, do mais recente para o mais antigo.</p>',
    cols: ['customer_id', 'order_id', 'created_at', 'total'],
    ordered: true,
    hints: [
      '“Os N primeiros de cada grupo” é o caso clássico do <code>LATERAL</code>: para cada cliente, uma subconsulta com <code>ORDER BY created_at DESC LIMIT 2</code> que enxerga <code>c.id</code>.',
      '<code>CROSS JOIN LATERAL</code> descarta os clientes sem pedidos (a subconsulta volta vazia), que é o que o enunciado pede.',
      'Calcule o total com uma subconsulta escalar ou outro <code>LATERAL</code> com <code>coalesce(sum(quantity * unit_price), 0)</code>, para o pedido sem itens dar 0 em vez de sumir.',
    ],
    starter: `SELECT c.id AS customer_id, p.id AS order_id, p.created_at
FROM customers c
CROSS JOIN LATERAL (
  SELECT id, created_at
  FROM orders
  WHERE customer_id = c.id
  -- TODO: os 2 mais recentes
) p
ORDER BY customer_id, created_at DESC;
-- TODO: coluna total
`,
    solution: `SELECT c.id AS customer_id, p.id AS order_id, p.created_at, t.total
FROM customers c
CROSS JOIN LATERAL (
  SELECT id, created_at
  FROM orders
  WHERE customer_id = c.id
  ORDER BY created_at DESC
  LIMIT 2
) p
CROSS JOIN LATERAL (
  SELECT coalesce(sum(quantity * unit_price), 0) AS total
  FROM order_items
  WHERE order_id = p.id
) t
ORDER BY customer_id, created_at DESC;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Pedido novo sem itens',
        d: 'A Elisa (5) faz um pedido em janeiro de 2026 ainda sem itens: ele é o mais recente, com total 0.',
        setup: `INSERT INTO orders VALUES (241, 5, '2026-01-10 10:00-03', 'pendente', NULL);`,
      },
      {
        n: 'Cliente com um pedido só',
        d: 'Uma cliente nova com um único pedido aparece com uma linha.',
        setup: `INSERT INTO customers (id, name, email, city, state, created_at) VALUES (31, 'Zélia Prado', 'zelia@exemplo.com', 'Santos', 'SP', '2025-10-01'); INSERT INTO orders VALUES (241, 31, '2025-10-02 10:00-03', 'entregue', NULL); INSERT INTO order_items VALUES (241, 27, 2, 89.90);`,
      },
    ],
  },
  {
    id: 'livros-longos',
    mod: 1,
    title: 'Livros longos',
    concept: 'JSONB e arrays',
    manual: ['c10-2', 'c10-6'],
    summary: '<p>Os atributos dos produtos ficam em <code>attributes</code> (<code>jsonb</code>) e as etiquetas em <code>tags</code> (<code>text[]</code>). Liste os produtos com o atributo <code>pages</code> <b>maior que 350</b> que <b>não</b> tenham a tag <code>classico</code>. Colunas: <code>name</code>, <code>author</code> (texto) e <code>pages</code> (inteiro), do livro mais longo para o mais curto.</p>',
    cols: ['name', 'author', 'pages'],
    ordered: true,
    hints: [
      `<code>-&gt;&gt;</code> devolve texto: <code>attributes -&gt;&gt; 'author'</code>. Para comparar números, converta: <code>(attributes -&gt;&gt; 'pages')::int</code>.`,
      `Comparar texto dá a ordem do dicionário: <code>'1200' &lt; '350'</code> e <code>'90' &gt; '350'</code>. No banco original isso passa despercebido; nos outros cenários, não.`,
      `Para a tag, <code>NOT ('classico' = ANY(tags))</code> ou <code>NOT tags @&gt; ARRAY['classico']</code>. Produtos sem o atributo têm <code>pages</code> nulo e já ficam de fora do <code>&gt; 350</code>.`,
    ],
    starter: `SELECT name,
       attributes ->> 'author'   AS author,
       attributes ->> 'pages' AS pages
FROM products
WHERE attributes ->> 'pages' > '350'
-- TODO: tirar os clássicos
ORDER BY pages DESC;
`,
    solution: `SELECT name,
       attributes ->> 'author' AS author,
       (attributes ->> 'pages')::int AS pages
FROM products
WHERE (attributes ->> 'pages')::int > 350
  AND NOT tags @> ARRAY['classico']
ORDER BY pages DESC;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Um livro de 1.200 páginas',
        d: 'Entra “Guerra e Paz”, com 1200 páginas.',
        setup: `INSERT INTO products VALUES (35, 'Guerra e Paz', 13, 129.90, 12, true, '{"author": "Liev Tolstói", "pages": 1200}', '{livro}');`,
      },
      {
        n: 'Um livro de 90 páginas',
        d: 'Entra “A Metamorfose”, com 90 páginas.',
        setup: `INSERT INTO products VALUES (35, 'A Metamorfose', 13, 39.90, 30, true, '{"author": "Franz Kafka", "pages": 90}', '{livro}');`,
      },
      {
        n: 'Um livro de 350 páginas',
        d: 'Entra “Ensaio sobre a Cegueira”, numa edição de 350 páginas: não é maior que 350.',
        setup: `INSERT INTO products VALUES (35, 'Ensaio sobre a Cegueira', 13, 69.90, 15, true, '{"author": "José Saramago", "pages": 350}', '{livro}');`,
      },
      {
        n: 'Duna deixa de ser clássico',
        d: 'A tag classico sai de Duna (680 páginas).',
        setup: `UPDATE products SET tags = array_remove(tags, 'classico') WHERE id = 27;`,
      },
    ],
    traps: [
      {
        on: 'fail',
        re: `->>\\s*'pages'\\s*\\)?\\s*>\\s*'`,
        msg: `<b>Comparação de texto.</b> <code>-&gt;&gt;</code> devolve <code>text</code>, e <code>'1200' &gt; '350'</code> é falso na ordem alfabética. Converta para número antes de comparar.`,
      },
    ],
  },
  {
    id: 'meses-seguidos',
    mod: 1,
    title: 'Meses seguidos de compra',
    concept: 'Gaps and islands',
    manual: ['c08-7'],
    summary: '<p>Encontre as sequências de <b>3 ou mais meses consecutivos</b> em que um cliente fez pelo menos um pedido <b>não cancelado</b>. Colunas: <code>customer_id</code>, <code>starts_at</code> e <code>ends_at</code> (tipo <code>date</code>, primeiro dia do mês) e <code>months</code>. Ordene por <code>months</code> (maior primeiro), <code>customer_id</code> e <code>starts_at</code>.</p>',
    cols: ['customer_id', 'starts_at', 'ends_at', 'months'],
    ordered: true,
    hints: [
      `Reduza a um mês por cliente: <code>SELECT DISTINCT customer_id, date_trunc('month', created_at)::date AS month</code>.`,
      `Numa sequência sem buracos, <code>month</code> e <code>row_number()</code> crescem juntos. Subtraia um do outro e o resultado fica constante dentro de cada ilha: <code>month - (row_number() OVER (PARTITION BY customer_id ORDER BY month)) * interval '1 month'</code>.`,
      'Converter o mês num número só com <code>extract(month …)</code> quebra na virada do ano. Use a aritmética de <code>interval</code> acima ou <code>ano * 12 + mês</code>. Depois, agrupe por cliente e pela chave da ilha e filtre <code>HAVING count(*) &gt;= 3</code>.',
    ],
    starter: `WITH m AS (
  SELECT DISTINCT customer_id, date_trunc('month', created_at)::date AS month
  FROM orders
  WHERE status <> 'cancelado'
)
SELECT customer_id, month,
       row_number() OVER (PARTITION BY customer_id ORDER BY month) AS rn
FROM m
ORDER BY customer_id, month;
-- TODO: transformar em ilhas (inicio, fim, meses) de 3 ou mais meses
`,
    solution: `WITH m AS (
  SELECT DISTINCT customer_id, date_trunc('month', created_at)::date AS month
  FROM orders
  WHERE status <> 'cancelado'
), islands AS (
  SELECT customer_id, month,
         month - (row_number() OVER (PARTITION BY customer_id ORDER BY month)) * interval '1 month' AS key
  FROM m
)
SELECT customer_id, min(month) AS starts_at, max(month) AS ends_at, count(*) AS months
FROM islands
GROUP BY customer_id, key
HAVING count(*) >= 3
ORDER BY months DESC, customer_id, starts_at;
`,
    tests: [
      { n: 'Banco original' },
      {
        n: 'Buraco no meio',
        d: 'Os pedidos da Sofia (19) em maio de 2025 são cancelados: a sequência de 7 meses vira duas de 3.',
        setup: `UPDATE orders SET status = 'cancelado' WHERE customer_id = 19 AND created_at >= '2025-05-01' AND created_at < '2025-06-01';`,
      },
      {
        n: 'Virada do ano',
        d: 'A Elisa (5), que comprou de outubro a dezembro, faz um pedido em janeiro de 2026: 4 meses seguidos.',
        setup: `INSERT INTO orders VALUES (241, 5, '2026-01-15 10:00-03', 'pendente', NULL);`,
      },
      {
        n: 'Dois pedidos no mesmo mês',
        d: 'O cliente 12 ganha um segundo pedido em fevereiro: não muda nada.',
        setup: `INSERT INTO orders VALUES (241, 12, '2025-02-20 10:00-03', 'entregue', NULL);`,
      },
    ],
  },
  {
    id: 'cobrar-pendentes',
    mod: 2,
    title: 'Cobrar os pedidos pendentes',
    concept: 'INSERT … SELECT e RETURNING',
    manual: ['c03-3', 'c03-4'],
    summary: '<p>Registre em <code>payments</code> um pagamento <b>pix ainda não confirmado</b> (<code>paid_at</code> nulo) para cada pedido <b>pendente que ainda não tem pagamento</b> e que tem itens. O <code>value</code> é o total dos itens. A tabela não gera <code>id</code> sozinha: continue a numeração a partir do maior <code>id</code> atual, em ordem de <code>order_id</code>. Devolva com <code>RETURNING</code>: <code>id</code>, <code>order_id</code> e <code>value</code>.</p>',
    cols: ['id', 'order_id', 'value'],
    hints: [
      '<code>INSERT INTO payments (id, order_id, method, value, paid_at) SELECT …</code> insere o resultado de uma consulta inteira de uma vez.',
      'O <code>id</code> sai de <code>(SELECT max(id) FROM payments) + row_number() OVER (ORDER BY p.id)</code>. O total vem de um <code>GROUP BY p.id</code> sobre <code>order_items</code>.',
      'Filtre os pedidos que já têm pagamento com <code>NOT EXISTS (SELECT 1 FROM payments x WHERE x.order_id = p.id)</code>. O <code>JOIN</code> com os itens já descarta os pedidos sem itens.',
    ],
    starter: `INSERT INTO payments (id, order_id, method, value, paid_at)
SELECT (SELECT max(id) FROM payments) + row_number() OVER (ORDER BY p.id),
       p.id, 'pix',
       0,          -- TODO: total dos itens
       NULL
FROM orders p
WHERE p.status = 'pendente'
-- TODO: só quem ainda não tem pagamento (e tem itens)
RETURNING id, order_id, value;
`,
    solution: `INSERT INTO payments (id, order_id, method, value, paid_at)
SELECT (SELECT max(id) FROM payments) + row_number() OVER (ORDER BY p.id),
       p.id, 'pix', sum(i.quantity * i.unit_price), NULL
FROM orders p
JOIN order_items i ON i.order_id = p.id
WHERE p.status = 'pendente'
  AND NOT EXISTS (SELECT 1 FROM payments x WHERE x.order_id = p.id)
GROUP BY p.id
RETURNING id, order_id, value;
`,
    tests: [
      { n: 'RETURNING no banco original' },
      {
        n: 'Tabela depois do INSERT',
        check: 'state',
        verify: 'SELECT id, order_id, method, value, paid_at FROM payments WHERE id > 224 ORDER BY id',
        ordered: true,
      },
      {
        n: 'Pendente sem itens',
        d: 'Um pedido pendente novo, sem itens, não recebe pagamento.',
        setup: `INSERT INTO orders VALUES (241, 3, '2025-12-31 09:00-03', 'pendente', NULL);`,
      },
      {
        n: 'Pendente que já tem pagamento',
        d: 'O pedido 29 já tem um pagamento de cartão (id 225): ele fica de fora e a numeração começa em 226.',
        setup: `INSERT INTO payments VALUES (225, 29, 'cartao', 100.00, NULL);`,
      },
      {
        n: 'Buraco na numeração',
        d: 'O pagamento 100 é apagado: o maior id continua 224, mas agora há 223 linhas. Contar as linhas não dá o próximo id.',
        setup: 'DELETE FROM payments WHERE id = 100;',
      },
      {
        n: 'Último pagamento apagado',
        d: 'O pagamento 224 é apagado: o maior id passa a ser 223 e a numeração continua em 224.',
        setup: 'DELETE FROM payments WHERE id = 224;',
      },
    ],
  },
  {
    id: 'baixar-estoque',
    mod: 2,
    title: 'Baixar o estoque',
    concept: 'UPDATE … FROM',
    manual: ['c03-5'],
    summary: '<p>Os pedidos com status <b>pago</b> ainda não saíram do estoque. Subtraia de <code>products.stock</code> a quantidade vendida nesses pedidos. Um mesmo produto pode estar em vários pedidos pagos. Se a venda for maior que o estoque, ele vai a <code>0</code> (nunca fica negativo). Os demais produtos não mudam.</p>',
    hints: [
      '<code>UPDATE products pr SET stock = … FROM (…) v WHERE v.product_id = pr.id</code> atualiza só os produtos que têm par em <code>v</code>.',
      'Se <code>v</code> tiver duas linhas para o mesmo produto, o <code>UPDATE … FROM</code> aplica só uma delas, sem erro. Agregue antes: <code>SELECT product_id, sum(quantity) AS sold … GROUP BY product_id</code>.',
      'Para não passar de zero (e não violar o <code>CHECK (stock &gt;= 0)</code>), use <code>greatest(pr.stock - v.sold, 0)</code>.',
    ],
    starter: `UPDATE products pr
SET stock = pr.stock - i.quantity
FROM order_items i
JOIN orders p ON p.id = i.order_id
WHERE i.product_id = pr.id
  AND p.status = 'pago';
`,
    solution: `UPDATE products pr
SET stock = greatest(pr.stock - v.sold, 0)
FROM (
  SELECT i.product_id, sum(i.quantity) AS sold
  FROM order_items i
  JOIN orders p ON p.id = i.order_id
  WHERE p.status = 'pago'
  GROUP BY i.product_id
) v
WHERE v.product_id = pr.id;
`,
    tests: [
      {
        n: 'Estoque depois do UPDATE',
        check: 'state',
        verify: 'SELECT id, stock FROM products ORDER BY id',
        ordered: true,
      },
      {
        n: 'Só produtos com estoque folgado',
        d: 'Todo produto passa a ter 500 unidades antes da baixa.',
        check: 'state',
        setup: 'UPDATE products SET stock = 500;',
        verify: 'SELECT id, stock FROM products ORDER BY id',
        ordered: true,
      },
      {
        n: 'Nenhum pedido pago',
        d: 'Os pedidos pagos viram enviados: nada muda.',
        check: 'state',
        setup: `UPDATE orders SET status = 'enviado' WHERE status = 'pago';`,
        verify: 'SELECT id, stock FROM products ORDER BY id',
        ordered: true,
      },
    ],
    traps: [
      {
        on: 'code:23514',
        msg: '<b>O <code>CHECK (stock &gt;= 0)</code> barrou o <code>UPDATE</code>.</b> Alguns produtos vendidos estão com estoque 0. O enunciado pede que o estoque pare em zero: <code>greatest(…, 0)</code>.',
      },
    ],
  },
  {
    id: 'arquivar-avaliacoes',
    mod: 2,
    title: 'Arquivar avaliações',
    concept: 'DELETE com RETURNING num CTE',
    manual: ['c03-6', 'c03-10'],
    prep: 'CREATE TABLE reviews_archive (id int PRIMARY KEY, product_id int NOT NULL, rating int NOT NULL);',
    summary: '<p>Mova para <code>reviews_archive (id, product_id, rating)</code> as avaliações com <b>nota 1 ou 2</b> criadas <b>antes de julho de 2025</b>, apagando-as de <code>reviews</code>. Tudo num <b>único comando</b>: se o arquivamento falhar, nada pode ter sido apagado. A tabela de arquivo já existe (vazia) em todos os testes.</p>',
    hints: [
      '<code>DELETE … RETURNING</code> devolve as linhas apagadas, como uma consulta.',
      'Um CTE pode conter um <code>DELETE</code>: <code>WITH deleted AS (DELETE FROM reviews WHERE … RETURNING id, product_id, rating)</code>.',
      'O comando principal insere o que o CTE devolveu: <code>INSERT INTO reviews_archive SELECT id, product_id, rating FROM deleted</code>. É um só comando, numa só transação.',
    ],
    starter: `INSERT INTO reviews_archive (id, product_id, rating)
SELECT id, product_id, rating
FROM reviews
WHERE rating <= 2 AND created_at < '2025-07-01';

DELETE FROM reviews
WHERE rating <= 2 AND created_at < '2025-07-01';
-- TODO: um comando só
`,
    solution: `WITH deleted AS (
  DELETE FROM reviews
  WHERE rating <= 2
    AND created_at < '2025-07-01'
  RETURNING id, product_id, rating
)
INSERT INTO reviews_archive (id, product_id, rating)
SELECT id, product_id, rating
FROM deleted;
`,
    tests: [
      { n: 'Um comando só', check: 'stmts', max: 1 },
      {
        n: 'Arquivo depois do comando',
        check: 'state',
        verify: 'SELECT id, product_id, rating FROM reviews_archive ORDER BY id',
        ordered: true,
      },
      {
        n: 'Avaliações que sobraram',
        check: 'state',
        verify: `SELECT rating, count(*) AS reviews, count(*) FILTER (WHERE created_at < '2025-07-01') AS before_july FROM reviews GROUP BY rating ORDER BY rating`,
        ordered: true,
      },
      {
        n: 'Nada para arquivar',
        d: 'Todas as notas 1 e 2 viram 3.',
        check: 'state',
        setup: 'UPDATE reviews SET rating = 3 WHERE rating <= 2;',
        verify: 'SELECT (SELECT count(*) FROM reviews_archive) AS archived, (SELECT count(*) FROM reviews) AS remaining',
      },
      {
        n: 'Avaliação de 1º de julho fica',
        d: 'Todas as avaliações de nota 1 passam para 01/07/2025 e as de nota 2 para 30/06/2025: só as de nota 2 são arquivadas.',
        check: 'state',
        setup: `UPDATE reviews SET created_at = '2025-07-01' WHERE rating = 1; UPDATE reviews SET created_at = '2025-06-30' WHERE rating = 2;`,
        verify: 'SELECT (SELECT count(*) FROM reviews_archive WHERE rating = 1) AS rating1_archived, (SELECT count(*) FROM reviews_archive WHERE rating = 2) AS rating2_archived, (SELECT count(*) FROM reviews WHERE rating <= 2) AS remaining_write_offs',
      },
    ],
  },
  {
    id: 'upsert-vendas',
    mod: 2,
    title: 'Placar de vendas com UPSERT',
    concept: 'INSERT … ON CONFLICT',
    manual: ['c03-7'],
    prep: `CREATE TABLE product_sales (
  product_id    int PRIMARY KEY REFERENCES products (id),
  units      int NOT NULL,
  updated_at date NOT NULL
);
INSERT INTO product_sales
SELECT i.product_id, sum(i.quantity), date '2025-11-30'
FROM order_items i JOIN orders p ON p.id = i.order_id
WHERE p.created_at < '2025-12-01' AND p.status <> 'cancelado' AND i.product_id <= 20
GROUP BY i.product_id;`,
    summary: `<p>A tabela <code>product_sales (product_id, units, updated_at)</code> tem as unidades vendidas até novembro, só dos produtos 1 a 20. Acrescente as vendas de <b>dezembro de 2025</b> (pedidos não cancelados): para cada produto vendido em dezembro, some as unidades às que já estão lá, ou crie a linha se ela não existir, e marque <code>updated_at = '2025-12-31'</code>. Produtos sem venda em dezembro não mudam.</p>`,
    hints: [
      '<code>INSERT … ON CONFLICT (product_id) DO UPDATE SET units = product_sales.units + EXCLUDED.units</code>: <code>EXCLUDED</code> é a linha que você tentou inserir.',
      'Se o <code>SELECT</code> trouxer duas linhas para o mesmo produto, o Postgres recusa com “ON CONFLICT DO UPDATE command cannot affect row a second time”. Agregue antes: uma linha por produto.',
      'O <code>SELECT</code> fica: itens dos pedidos de dezembro não cancelados, <code>GROUP BY i.product_id</code>, com <code>sum(i.quantity)</code>.',
    ],
    starter: `INSERT INTO product_sales (product_id, units, updated_at)
SELECT i.product_id, i.quantity, date '2025-12-31'
FROM order_items i
JOIN orders p ON p.id = i.order_id
WHERE p.created_at >= '2025-12-01' AND p.created_at < '2026-01-01'
  AND p.status <> 'cancelado'
ON CONFLICT (product_id) DO NOTHING;
`,
    solution: `INSERT INTO product_sales (product_id, units, updated_at)
SELECT i.product_id, sum(i.quantity), date '2025-12-31'
FROM order_items i
JOIN orders p ON p.id = i.order_id
WHERE p.created_at >= '2025-12-01' AND p.created_at < '2026-01-01'
  AND p.status <> 'cancelado'
GROUP BY i.product_id
ON CONFLICT (product_id) DO UPDATE
SET units      = product_sales.units + EXCLUDED.units,
    updated_at = EXCLUDED.updated_at;
`,
    tests: [
      {
        n: 'Tabela depois do UPSERT',
        check: 'state',
        verify: 'SELECT product_id, units, updated_at FROM product_sales ORDER BY product_id',
        ordered: true,
      },
      {
        n: 'Tabela vazia',
        d: 'product_sales começa vazia: tudo vira INSERT.',
        check: 'state',
        setup: 'DELETE FROM product_sales;',
        verify: 'SELECT product_id, units, updated_at FROM product_sales ORDER BY product_id',
        ordered: true,
      },
      {
        n: 'Pedido de dezembro cancelado',
        d: 'Os pedidos de dezembro com Duna (27) são cancelados.',
        check: 'state',
        setup: `UPDATE orders SET status = 'cancelado' WHERE created_at >= '2025-12-01' AND id IN (SELECT order_id FROM order_items WHERE product_id = 27);`,
        verify: 'SELECT product_id, units, updated_at FROM product_sales ORDER BY product_id',
        ordered: true,
      },
      {
        n: 'Último meio segundo do ano',
        d: 'O pedido 29 passa para 31/12/2025 às 23:59:59,5: ainda é dezembro de 2025.',
        check: 'state',
        setup: `UPDATE orders SET created_at = '2025-12-31 23:59:59.5-03' WHERE id = 29;`,
        verify: 'SELECT product_id, units, updated_at FROM product_sales ORDER BY product_id',
        ordered: true,
      },
    ],
    traps: [
      {
        on: 'code:21000',
        msg: '<b>“cannot affect row a second time”.</b> O mesmo produto aparece em mais de uma linha do seu <code>SELECT</code> (um por item vendido), e o <code>ON CONFLICT</code> não atualiza a mesma linha duas vezes no mesmo comando. Agregue por produto antes.',
      },
    ],
  },
  {
    id: 'sincronizar-catalogo',
    mod: 2,
    title: 'Sincronizar o catálogo de livros',
    concept: 'MERGE',
    manual: ['c03-8'],
    prep: `CREATE TABLE feed_books (
  product_id   int PRIMARY KEY,
  name         text NOT NULL,
  category_id int NOT NULL,
  price        numeric(10,2) NOT NULL,
  stock      int NOT NULL
);
INSERT INTO feed_books VALUES
  (23, 'Designing Data-Intensive Applications', 12, 289.00, 50),
  (24, 'Database Internals',                    12, 279.00, 30),
  (25, 'SQL Performance Explained',             12, 199.00, 40),
  (27, 'Duna',                                  13,  89.90, 60),
  (28, 'Fundação',                              13,  74.90, 70),
  (35, 'The Art of PostgreSQL',                 12, 239.00, 15),
  (36, 'Neuromancer: edição de 40 anos',        13,  99.90, 20);`,
    summary: '<p>A tabela <code>feed_books (product_id, name, category_id, price, stock)</code> é o catálogo completo que a distribuidora de livros mandou hoje. Sincronize <code>products</code> com ela num <b>único comando</b>:</p><ul><li>livro do feed que já existe, com <code>price</code> ou <code>stock</code> diferente: atualize os dois;</li><li>livro do feed que já existe e está igual: não toque;</li><li>livro do feed que não existe: insira (ativo, com atributos e tags no padrão da tabela);</li><li>livro do catálogo (categorias 12 e 13) que <b>sumiu do feed</b> e ainda está ativo: marque <code>active = false</code>.</li></ul><p>Devolva o que aconteceu com <code>RETURNING merge_action() AS action, p.id</code>. Os produtos das outras categorias não mudam.</p>',
    cols: ['action', 'id'],
    hints: [
      '<code>MERGE INTO products p USING feed_books f ON f.product_id = p.id</code> junta as duas tabelas. Cada <code>WHEN</code> trata um caso; vale o primeiro que se aplica.',
      'Cada <code>WHEN</code> aceita uma condição extra. <code>WHEN MATCHED AND (p.price, p.stock) IS DISTINCT FROM (f.price, f.stock) THEN UPDATE …</code> deixa os livros iguais sem nenhuma ação, e eles nem aparecem no <code>RETURNING</code>.',
      'São três cláusulas: <code>WHEN MATCHED AND … THEN UPDATE</code>, <code>WHEN NOT MATCHED THEN INSERT (…) VALUES (…)</code> e <code>WHEN NOT MATCHED BY SOURCE AND p.category_id IN (12, 13) AND p.active THEN UPDATE SET active = false</code>. Sem a condição da categoria, a última desativaria a loja inteira.',
    ],
    starter: `MERGE INTO products p
USING feed_books f ON f.product_id = p.id
WHEN MATCHED THEN
  UPDATE SET price = f.price, stock = f.stock
-- TODO: não tocar nos iguais, inserir os novos, desativar os que sumiram do feed
RETURNING merge_action() AS action, p.id;
`,
    solution: `MERGE INTO products p
USING feed_books f ON f.product_id = p.id
WHEN MATCHED AND (p.price, p.stock) IS DISTINCT FROM (f.price, f.stock) THEN
  UPDATE SET price = f.price, stock = f.stock
WHEN NOT MATCHED THEN
  INSERT (id, name, category_id, price, stock)
  VALUES (f.product_id, f.name, f.category_id, f.price, f.stock)
WHEN NOT MATCHED BY SOURCE AND p.category_id IN (12, 13) AND p.active THEN
  UPDATE SET active = false
RETURNING merge_action() AS action, p.id;
`,
    tests: [
      { n: 'Um comando só', check: 'stmts', max: 1 },
      {
        n: 'O que o MERGE fez',
        d: 'Três livros atualizados, dois inseridos, dois desativados. Os dois que estavam iguais não aparecem.',
      },
      {
        n: 'Livros depois do MERGE',
        check: 'state',
        verify: 'SELECT id, name, price, stock, active FROM products WHERE category_id IN (12, 13) ORDER BY id',
        ordered: true,
      },
      {
        n: 'O resto da loja não muda',
        check: 'state',
        verify: 'SELECT count(*) AS products, count(*) FILTER (WHERE active) AS active_count, sum(stock) AS stock, sum(price) AS prices FROM products WHERE category_id NOT IN (12, 13)',
      },
      {
        n: 'Livro que já estava inativo',
        d: 'O Programador Pragmático (26) já estava inativo antes do MERGE: não há o que fazer com ele.',
        setup: 'UPDATE products SET active = false WHERE id = 26;',
      },
      {
        n: 'Feed vazio',
        d: 'A distribuidora mandou um catálogo vazio: todos os livros ativos são desativados e nada é inserido.',
        setup: 'DELETE FROM feed_books;',
      },
      {
        n: 'Feed idêntico ao catálogo',
        d: 'O feed é uma cópia exata dos livros da loja: o MERGE não faz nada.',
        setup: 'DELETE FROM feed_books; INSERT INTO feed_books SELECT id, name, category_id, price, stock FROM products WHERE category_id IN (12, 13);',
      },
    ],
  },
  {
    id: 'tabela-cupons',
    mod: 2,
    title: 'Tabela de cupons com regras',
    concept: 'Constraints',
    manual: ['c02-7', 'c02-8'],
    summary: '<p>Crie a tabela <code>coupons</code> com as colunas <code>code text</code>, <code>discount_pct int</code>, <code>valid_de date</code>, <code>valid_until date</code>, <code>maximum_usage int</code> e <code>category_id int</code>, garantindo as regras no próprio banco:</p><ul><li><code>code</code> é obrigatório e único <b>sem diferenciar maiúsculas</b>: <code>Natal</code> e <code>NATAL</code> são o mesmo cupom;</li><li><code>discount_pct</code> é obrigatório, de 1 a 90;</li><li><code>valid_de</code> e <code>valid_until</code> são obrigatórios, e o fim vem <b>depois</b> do início;</li><li><code>maximum_usage</code> é opcional, mas se for informado é positivo;</li><li><code>category_id</code> é opcional, mas se for informada precisa existir em <code>categories</code>.</li></ul><p>Cada teste tenta um <code>INSERT</code> e confere se o banco aceita ou recusa com o código de erro certo.</p>',
    hints: [
      'Obrigatório é <code>NOT NULL</code>. Faixas e comparações entre colunas são <code>CHECK</code>: <code>CHECK (discount_pct BETWEEN 1 AND 90)</code>, <code>CHECK (valid_until &gt; valid_de)</code>.',
      'Um <code>CHECK</code> com <code>NULL</code> passa (o resultado é desconhecido, não falso). Por isso <code>CHECK (maximum_usage &gt; 0)</code> já aceita o nulo, e <code>category_id int REFERENCES categories (id)</code> também.',
      '<code>UNIQUE (code)</code> diferencia maiúsculas. Para unicidade sem diferenciar, crie um índice único de expressão depois da tabela: <code>CREATE UNIQUE INDEX ON coupons (lower(code))</code>.',
    ],
    starter: `CREATE TABLE coupons (
  code       text,
  discount_pct int,
  valid_de    date,
  valid_until   date,
  maximum_usage   int,
  category_id int
  -- TODO: as regras
);
`,
    solution: `CREATE TABLE coupons (
  code       text NOT NULL,
  discount_pct int  NOT NULL CHECK (discount_pct BETWEEN 1 AND 90),
  valid_de    date NOT NULL,
  valid_until   date NOT NULL,
  maximum_usage   int  CHECK (maximum_usage > 0),
  category_id int  REFERENCES categories (id),
  CHECK (valid_until > valid_de)
);
CREATE UNIQUE INDEX coupons_code_key ON coupons (lower(code));
`,
    tests: [
      {
        n: 'Cupom completo e válido',
        check: 'probe',
        expect: 'ok',
        sql: `INSERT INTO coupons (code, discount_pct, valid_de, valid_until, maximum_usage, category_id) VALUES ('NATAL', 15, '2025-12-01', '2025-12-26', 500, 11)`,
      },
      {
        n: 'Sem uso máximo nem categoria',
        check: 'probe',
        expect: 'ok',
        sql: `INSERT INTO coupons (code, discount_pct, valid_de, valid_until) VALUES ('VOLTA', 10, '2026-01-02', '2026-01-31')`,
      },
      {
        n: 'Desconto 0',
        check: 'probe',
        expect: '23514',
        sql: `INSERT INTO coupons (code, discount_pct, valid_de, valid_until) VALUES ('ZERO', 0, '2026-01-01', '2026-02-01')`,
      },
      {
        n: 'Desconto 95',
        check: 'probe',
        expect: '23514',
        sql: `INSERT INTO coupons (code, discount_pct, valid_de, valid_until) VALUES ('QUASEGRATIS', 95, '2026-01-01', '2026-02-01')`,
      },
      {
        n: 'Desconto 90 (limite)',
        check: 'probe',
        expect: 'ok',
        sql: `INSERT INTO coupons (code, discount_pct, valid_de, valid_until) VALUES ('LIMITE', 90, '2026-01-01', '2026-02-01')`,
      },
      {
        n: 'Desconto 1 (limite)',
        check: 'probe',
        expect: 'ok',
        sql: `INSERT INTO coupons (code, discount_pct, valid_de, valid_until) VALUES ('SIMBOLICO', 1, '2026-01-01', '2026-02-01')`,
      },
      {
        n: 'Sem desconto informado',
        check: 'probe',
        expect: '23502',
        sql: `INSERT INTO coupons (code, valid_de, valid_until) VALUES ('VAZIO', '2026-01-01', '2026-02-01')`,
      },
      {
        n: 'Código repetido',
        check: 'probe',
        expect: '23505',
        sql: `INSERT INTO coupons (code, discount_pct, valid_de, valid_until) VALUES ('NATAL', 10, '2025-12-01', '2025-12-26'), ('NATAL', 20, '2025-12-01', '2025-12-26')`,
      },
      {
        n: 'Mesmo código em minúsculas',
        check: 'probe',
        expect: '23505',
        sql: `INSERT INTO coupons (code, discount_pct, valid_de, valid_until) VALUES ('NATAL', 10, '2025-12-01', '2025-12-26'), ('natal', 20, '2025-12-01', '2025-12-26')`,
      },
      {
        n: 'Validade invertida',
        check: 'probe',
        expect: '23514',
        sql: `INSERT INTO coupons (code, discount_pct, valid_de, valid_until) VALUES ('AVESSO', 10, '2026-02-01', '2026-01-01')`,
      },
      {
        n: 'Validade de um dia só (fim = início)',
        check: 'probe',
        expect: '23514',
        sql: `INSERT INTO coupons (code, discount_pct, valid_de, valid_until) VALUES ('RELAMPAGO', 10, '2026-01-01', '2026-01-01')`,
      },
      {
        n: 'Sem data de início',
        check: 'probe',
        expect: '23502',
        sql: `INSERT INTO coupons (code, discount_pct, valid_until) VALUES ('SEMINICIO', 10, '2026-01-01')`,
      },
      {
        n: 'Sem código',
        check: 'probe',
        expect: '23502',
        sql: `INSERT INTO coupons (discount_pct, valid_de, valid_until) VALUES (10, '2026-01-01', '2026-02-01')`,
      },
      {
        n: 'Sem data de fim',
        check: 'probe',
        expect: '23502',
        sql: `INSERT INTO coupons (code, discount_pct, valid_de) VALUES ('SEMFIM', 10, '2026-01-01')`,
      },
      {
        n: 'Uso máximo 0',
        check: 'probe',
        expect: '23514',
        sql: `INSERT INTO coupons (code, discount_pct, valid_de, valid_until, maximum_usage) VALUES ('NINGUEM', 10, '2026-01-01', '2026-02-01', 0)`,
      },
      {
        n: 'Categoria inexistente',
        check: 'probe',
        expect: '23503',
        sql: `INSERT INTO coupons (code, discount_pct, valid_de, valid_until, category_id) VALUES ('FANTASMA', 10, '2026-01-01', '2026-02-01', 99)`,
      },
    ],
  },
  {
    id: 'reservas-sala',
    mod: 2,
    title: 'Reservas que não se sobrepõem',
    concept: 'EXCLUDE e ranges',
    manual: ['c10-9', 'c02-9'],
    summary: '<p>Crie a tabela <code>bookings</code> para as salas de reunião, com <code>id</code> (inteiro gerado pelo banco, chave primária), <code>room int</code>, <code>employee_id int</code> e <code>period tstzrange</code>, garantindo no próprio banco:</p><ul><li>as três colunas são obrigatórias, e <code>employee_id</code> precisa existir em <code>employees</code>;</li><li>a mesma sala <b>não pode ter duas reservas que se sobreponham</b>, nem em parte;</li><li>reservas encostadas (uma termina às 10h, a outra começa às 10h) são permitidas, assim como o mesmo horário em salas diferentes;</li><li>o período não pode ser vazio e precisa ter início e fim.</li></ul><p>Cada teste tenta um <code>INSERT</code> e confere se o banco aceita ou recusa com o código de erro certo.</p>',
    hints: [
      '<code>UNIQUE (room, period)</code> só barra o período <b>idêntico</b>. “Não se sobrepõem” é o operador <code>&amp;&amp;</code> dos ranges, e a constraint que aceita operadores é a <code>EXCLUDE</code>.',
      '<code>EXCLUDE USING gist (room WITH =, period WITH &amp;&amp;)</code>: recusa duas linhas em que a sala é igual <b>e</b> os períodos se sobrepõem. A extensão <code>btree_gist</code>, que permite o <code>=</code> de inteiros num índice GiST, já está instalada.',
      'Um range <code>[09:00, 10:00)</code> não inclui as 10h, então não se sobrepõe a <code>[10:00, 11:00)</code>. Para o resto: <code>CHECK (NOT isempty(period) AND NOT lower_inf(period) AND NOT upper_inf(period))</code>.',
    ],
    starter: `CREATE TABLE bookings (
  id             int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  room           int NOT NULL,
  employee_id int NOT NULL REFERENCES employees (id),
  period        tstzrange NOT NULL,
  UNIQUE (room, period)   -- só barra o período idêntico
);
`,
    solution: `CREATE TABLE bookings (
  id             int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  room           int NOT NULL,
  employee_id int NOT NULL REFERENCES employees (id),
  period        tstzrange NOT NULL,
  CHECK (NOT isempty(period) AND NOT lower_inf(period) AND NOT upper_inf(period)),
  EXCLUDE USING gist (room WITH =, period WITH &&)
);
`,
    tests: [
      {
        n: 'Reserva simples',
        check: 'probe',
        expect: 'ok',
        sql: `INSERT INTO bookings (room, employee_id, period) VALUES (1, 6, '[2026-03-02 09:00-03, 2026-03-02 10:00-03)')`,
      },
      {
        n: 'Reservas encostadas',
        check: 'probe',
        expect: 'ok',
        sql: `INSERT INTO bookings (room, employee_id, period) VALUES (1, 6, '[2026-03-02 09:00-03, 2026-03-02 10:00-03)'), (1, 7, '[2026-03-02 10:00-03, 2026-03-02 11:00-03)')`,
      },
      {
        n: 'Mesmo horário em outra sala',
        check: 'probe',
        expect: 'ok',
        sql: `INSERT INTO bookings (room, employee_id, period) VALUES (1, 6, '[2026-03-02 09:00-03, 2026-03-02 10:00-03)'), (2, 7, '[2026-03-02 09:00-03, 2026-03-02 10:00-03)')`,
      },
      {
        n: 'Sobreposição parcial',
        check: 'probe',
        expect: '23P01',
        sql: `INSERT INTO bookings (room, employee_id, period) VALUES (1, 6, '[2026-03-02 09:00-03, 2026-03-02 10:00-03)'), (1, 7, '[2026-03-02 09:30-03, 2026-03-02 10:30-03)')`,
      },
      {
        n: 'Uma reserva dentro da outra',
        check: 'probe',
        expect: '23P01',
        sql: `INSERT INTO bookings (room, employee_id, period) VALUES (3, 6, '[2026-03-02 08:00-03, 2026-03-02 12:00-03)'), (3, 7, '[2026-03-02 09:00-03, 2026-03-02 09:30-03)')`,
      },
      {
        n: 'Período idêntico',
        check: 'probe',
        expect: '23P01',
        sql: `INSERT INTO bookings (room, employee_id, period) VALUES (1, 6, '[2026-03-02 09:00-03, 2026-03-02 10:00-03)'), (1, 7, '[2026-03-02 09:00-03, 2026-03-02 10:00-03)')`,
      },
      {
        n: 'Sobreposição de um minuto',
        check: 'probe',
        expect: '23P01',
        sql: `INSERT INTO bookings (room, employee_id, period) VALUES (1, 6, '[2026-03-02 09:00-03, 2026-03-02 10:01-03)'), (1, 7, '[2026-03-02 10:00-03, 2026-03-02 11:00-03)')`,
      },
      {
        n: 'Período vazio',
        check: 'probe',
        expect: '23514',
        sql: `INSERT INTO bookings (room, employee_id, period) VALUES (1, 6, 'empty')`,
      },
      {
        n: 'Reserva sem fim',
        check: 'probe',
        expect: '23514',
        sql: `INSERT INTO bookings (room, employee_id, period) VALUES (1, 6, '[2026-03-02 09:00-03,)')`,
      },
      {
        n: 'Sem período',
        check: 'probe',
        expect: '23502',
        sql: 'INSERT INTO bookings (room, employee_id) VALUES (1, 6)',
      },
      {
        n: 'Sem sala',
        check: 'probe',
        expect: '23502',
        sql: `INSERT INTO bookings (employee_id, period) VALUES (6, '[2026-03-02 09:00-03, 2026-03-02 10:00-03)')`,
      },
      {
        n: 'Sem funcionário',
        check: 'probe',
        expect: '23502',
        sql: `INSERT INTO bookings (room, period) VALUES (1, '[2026-03-02 09:00-03, 2026-03-02 10:00-03)')`,
      },
      {
        n: 'Funcionário inexistente',
        check: 'probe',
        expect: '23503',
        sql: `INSERT INTO bookings (room, employee_id, period) VALUES (1, 999, '[2026-03-02 09:00-03, 2026-03-02 10:00-03)')`,
      },
    ],
  },
  {
    id: 'tags-normalizadas',
    mod: 2,
    title: 'Tirar as tags do array',
    concept: 'Normalização e muitos-para-muitos',
    manual: ['c11-3', 'c12-12'],
    summary: '<p>As etiquetas dos produtos estão num array (<code>products.tags</code>). Normalize-as em duas tabelas e preencha as duas a partir do array:</p><ul><li><code>tags (id, name)</code>: <code>id</code> inteiro gerado pelo banco, <code>name</code> obrigatório e único;</li><li><code>product_tags (product_id, tag_id)</code>: as duas colunas obrigatórias, com chaves estrangeiras para <code>products</code> e <code>tags</code>, e sem repetir o mesmo par.</li></ul><p>Não apague a coluna <code>tags</code> de <code>products</code>: os testes comparam as duas formas. Um array pode repetir a mesma etiqueta; na forma normalizada, cada par aparece uma vez.</p>',
    hints: [
      '<code>id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY</code> numera sozinho. Em <code>product_tags</code>, a chave primária composta <code>PRIMARY KEY (product_id, tag_id)</code> impede o par repetido.',
      '<code>unnest(tags)</code> transforma o array em linhas: <code>SELECT p.id, t FROM products p CROSS JOIN LATERAL unnest(p.tags) AS t</code>.',
      'Primeiro <code>INSERT INTO tags (name) SELECT DISTINCT unnest(tags) FROM products</code>; depois junte o <code>unnest</code> com <code>tags</code> pelo nome para achar o <code>tag_id</code>. Um array pode repetir a mesma etiqueta (<code>{house,house}</code>): use <code>SELECT DISTINCT</code> também no segundo <code>INSERT</code>, ou a chave primária recusa o par repetido.',
    ],
    starter: `CREATE TABLE tags (
  id   int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name text NOT NULL UNIQUE
);

CREATE TABLE product_tags (
  product_id int,
  tag_id     int
  -- TODO: obrigatórias, chaves estrangeiras e chave primária
);

INSERT INTO tags (name)
SELECT DISTINCT unnest(tags) FROM products;

-- TODO: preencher product_tags
`,
    solution: `CREATE TABLE tags (
  id   int GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name text NOT NULL UNIQUE
);

CREATE TABLE product_tags (
  product_id int NOT NULL REFERENCES products (id),
  tag_id     int NOT NULL REFERENCES tags (id),
  PRIMARY KEY (product_id, tag_id)
);

INSERT INTO tags (name)
SELECT DISTINCT unnest(tags) FROM products;

INSERT INTO product_tags (product_id, tag_id)
SELECT DISTINCT p.id, t.id
FROM products p
CROSS JOIN LATERAL unnest(p.tags) AS u(name)
JOIN tags t ON t.name = u.name;
`,
    tests: [
      {
        n: 'Mesmas tags por produto',
        check: 'state',
        verify: 'SELECT p.id, (SELECT array_agg(x ORDER BY x) FROM unnest(p.tags) x) AS in_array, (SELECT array_agg(t.name ORDER BY t.name) FROM product_tags pt JOIN tags t ON t.id = pt.tag_id WHERE pt.product_id = p.id) AS normalized FROM products p ORDER BY p.id',
        ordered: true,
      },
      {
        n: 'Uma linha por tag',
        check: 'state',
        verify: 'SELECT count(*) AS tags, count(DISTINCT name) AS names FROM tags',
      },
      {
        n: 'Produto sem tags',
        d: 'O Kindle (34) fica sem tags antes da migração.',
        check: 'state',
        setup: `UPDATE products SET tags = '{}' WHERE id = 34;`,
        verify: 'SELECT count(*) AS kindle_rows FROM product_tags WHERE product_id = 34',
      },
      {
        n: 'Etiqueta repetida no mesmo array',
        d: 'A Air fryer (16) fica com as tags {casa,casa,custo-beneficio}: o par (16, casa) entra uma vez só.',
        check: 'state',
        setup: `UPDATE products SET tags = '{casa,casa,custo-beneficio}' WHERE id = 16;`,
        verify: 'SELECT t.name FROM product_tags pt JOIN tags t ON t.id = pt.tag_id WHERE pt.product_id = 16 ORDER BY t.name',
        ordered: true,
      },
      {
        n: 'Par repetido é recusado',
        check: 'probe',
        expect: '23505',
        sql: 'INSERT INTO product_tags SELECT product_id, tag_id FROM product_tags LIMIT 1',
      },
      {
        n: 'Tag repetida é recusada',
        check: 'probe',
        expect: '23505',
        sql: `INSERT INTO tags (name) VALUES ('premium')`,
      },
      {
        n: 'Produto inexistente é recusado',
        check: 'probe',
        expect: '23503',
        sql: 'INSERT INTO product_tags SELECT 999, min(id) FROM tags',
      },
      {
        n: 'Tag inexistente é recusada',
        check: 'probe',
        expect: '23503',
        sql: 'INSERT INTO product_tags VALUES (1, 999)',
      },
      { n: 'Tag sem nome é recusada', check: 'probe', expect: '23502', sql: 'INSERT INTO tags (name) VALUES (NULL)' },
      {
        n: 'Par sem produto é recusado',
        check: 'probe',
        expect: '23502',
        sql: 'INSERT INTO product_tags (tag_id) SELECT min(id) FROM tags',
      },
      {
        n: 'Par sem tag é recusado',
        check: 'probe',
        expect: '23502',
        sql: 'INSERT INTO product_tags (product_id) VALUES (1)',
      },
      { n: 'id gerado pelo banco', check: 'probe', expect: 'ok', sql: `INSERT INTO tags (name) VALUES ('novidade')` },
    ],
  },
  {
    id: 'indice-cobertura',
    mod: 3,
    title: 'Extrato só pelo índice',
    concept: 'Índice composto e cobertura',
    manual: ['c14-3', 'c14-5'],
    sp: 'c16, public',
    needs: ['c16'],
    summary: `<p>Este módulo usa as tabelas grandes do capítulo 16 do guia: <code>sales</code> tem 120 mil linhas. A tela de extrato faz esta consulta para cada usuário:</p><pre class="q">SELECT created_at, total
FROM sales
WHERE user_id = 4242
  AND created_at &gt;= '2025-06-01'
ORDER BY created_at;</pre><p>Crie <b>um índice</b> com o qual ela seja respondida <b>só pelo índice</b> (<code>Index Only Scan</code>), <b>sem</b> <code>Sort</code> e sem ler a tabela.</p>`,
    hints: [
      'Hoje o plano usa o índice de <code>user_id</code>, lê a tabela (<code>Bitmap Heap Scan</code>) para filtrar a data e ordena no fim. Rode a consulta no Experimentar e veja.',
      'A ordem das colunas importa: igualdade antes de intervalo. Com <code>(user_id, created_at)</code>, as linhas do usuário já saem ordenadas por data, e o intervalo vira <code>Index Cond</code>.',
      'Para não visitar a tabela, o índice precisa ter todas as colunas da consulta: inclua <code>total</code>, como coluna extra ou com <code>INCLUDE (total)</code>.',
    ],
    starter: `-- Crie o índice aqui. Os testes rodam a consulta do extrato depois dele.
CREATE INDEX sales_statement_idx ON sales (user_id);
`,
    solution: `CREATE INDEX sales_statement_idx
  ON sales (user_id, created_at) INCLUDE (total);
`,
    tests: [
      {
        n: 'Plano: só pelo índice',
        check: 'plan',
        target: `SELECT created_at, total FROM sales WHERE user_id = 4242 AND created_at >= '2025-06-01' ORDER BY created_at`,
        has: ['Index Only Scan'],
        hasText: 'Index Only Scan',
        not: ['Sort', 'Seq Scan', 'Bitmap Heap Scan'],
        notText: 'Sort, Seq Scan nem Bitmap Heap Scan',
      },
      {
        n: 'Plano: outro usuário',
        check: 'plan',
        target: `SELECT created_at, total FROM sales WHERE user_id = 77 AND created_at >= '2025-03-15' ORDER BY created_at`,
        has: ['Index Only Scan'],
        hasText: 'Index Only Scan',
        not: ['Sort', 'Seq Scan', 'Bitmap Heap Scan'],
        notText: 'Sort, Seq Scan nem Bitmap Heap Scan',
      },
      {
        n: 'Igualdade antes de intervalo',
        d: 'A primeira coluna do índice é user_id e a segunda é created_at: o índice vai direto às linhas do usuário, já em ordem de data.',
        check: 'state',
        verify: `SELECT count(*) AS indexes_in_right_order FROM pg_index i WHERE i.indrelid = 'sales'::regclass AND i.indnkeyatts >= 2 AND (SELECT attname FROM pg_attribute WHERE attrelid = i.indrelid AND attnum = i.indkey[0]) = 'user_id' AND (SELECT attname FROM pg_attribute WHERE attrelid = i.indrelid AND attnum = i.indkey[1]) = 'created_at'`,
      },
      {
        n: 'O extrato continua igual',
        check: 'state',
        verify: `SELECT created_at, total FROM sales WHERE user_id = 4242 AND created_at >= '2025-06-01' ORDER BY created_at`,
        ordered: true,
      },
    ],
    forbid: [
      {
        re: 'enable_\\w+|SET\\s+(LOCAL\\s+)?\\w*cost',
        msg: 'Nada de mexer nas configurações do planner: o objetivo é que ele escolha o índice por conta própria.',
      },
    ],
    limit: 8000,
  },
  {
    id: 'sargable',
    mod: 3,
    title: 'Deixe a coluna em paz',
    concept: 'Sargability',
    manual: ['c16-2'],
    sp: 'c16, public',
    needs: ['c16'],
    summary: `<p>Esta consulta lista as vendas de março de 2025 do canal parceiro, mas faz um <code>Seq Scan</code> nas 120 mil linhas de <code>sales</code>, apesar do índice <code>sales_created_at_idx</code>:</p><pre class="q">SELECT id, total
FROM sales
WHERE date_trunc('month', created_at) = '2025-03-01'
  AND channel = 'parceiro';</pre><p><b>Reescreva</b> a consulta, sem criar índices, para que ela devolva as mesmas linhas usando o índice de <code>created_at</code>.</p>`,
    cols: ['id', 'total'],
    hints: [
      `O índice guarda <code>created_at</code>, não <code>date_trunc('month', created_at)</code>. Qualquer função aplicada à coluna obriga o banco a calcular a expressão linha a linha.`,
      'Deixe a coluna sozinha de um lado do operador e mova a conta para o lado das constantes: “o mês é março” é o mesmo que “<code>created_at</code> está entre o início de março e o início de abril”.',
      `<code>created_at &gt;= '2025-03-01' AND created_at &lt; '2025-04-01'</code>. Use <code>&lt;</code> no fim, não <code>&lt;=</code> nem <code>BETWEEN</code>: o primeiro instante de abril não é março.`,
    ],
    starter: `SELECT id, total
FROM sales
WHERE date_trunc('month', created_at) = '2025-03-01'
  AND channel = 'parceiro';
`,
    solution: `SELECT id, total
FROM sales
WHERE created_at >= '2025-03-01'
  AND created_at <  '2025-04-01'
  AND channel = 'parceiro';
`,
    tests: [
      { n: 'Mesmas linhas' },
      {
        n: 'Último instante de março',
        d: 'A venda 1 vira parceiro em 31/03/2025 às 23:59:59.',
        setup: `UPDATE sales SET created_at = '2025-03-31 23:59:59-03', channel = 'parceiro' WHERE id = 1;`,
      },
      {
        n: 'Meia-noite de 1º de abril',
        d: 'A venda 2 vira parceiro em 01/04/2025 às 00:00: já é abril.',
        setup: `UPDATE sales SET created_at = '2025-04-01 00:00-03', channel = 'parceiro' WHERE id = 2;`,
      },
      {
        n: 'Plano usa o índice de created_at',
        check: 'plan',
        target: '$last',
        has: ['sales_created_at_idx'],
        hasText: 'o índice sales_created_at_idx',
        not: ['Seq Scan on sales'],
        notText: 'Seq Scan em sales',
      },
    ],
    forbid: [
      {
        re: 'CREATE\\s+(UNIQUE\\s+)?INDEX',
        msg: 'Neste exercício, a ideia é reescrever a consulta, sem criar índices.',
      },
      { re: 'enable_\\w+', msg: 'Nada de desligar operações do planner: reescreva a consulta.' },
    ],
    limit: 8000,
  },
  {
    id: 'email-sem-caixa',
    mod: 3,
    title: 'Login sem diferenciar maiúsculas',
    concept: 'Índice de expressão',
    manual: ['c14-4', 'c14-6'],
    sp: 'c16, public',
    needs: ['c16'],
    summary: `<p>Os e-mails de <code>users</code> (20 mil linhas) foram gravados como cada pessoa digitou: <code>user1@exemplo.com</code>, <code>User3@Exemplo.com</code>. O login compara em minúsculas:</p><pre class="q">SELECT id, name
FROM users
WHERE lower(email) = 'user4242@exemplo.com';</pre><p>O índice <code>users_email_idx</code>, em <code>email</code>, não serve para essa consulta, e ela lê a tabela inteira. Crie <b>um índice</b> que resolva as duas coisas: o login passa a usar o índice, e o banco recusa dois cadastros cujo e-mail só difere por maiúsculas.</p>`,
    hints: [
      'O índice guarda os valores de <code>email</code>; a consulta procura valores de <code>lower(email)</code>. Para o planner são expressões diferentes, e ele não usa o índice.',
      'Um índice pode guardar o resultado de uma expressão: <code>CREATE INDEX … ON users (lower(email))</code>. A consulta precisa usar a mesma expressão, e a deste exercício já usa.',
      'Com <code>UNIQUE</code>, o mesmo índice garante a unicidade da expressão: <code>CREATE UNIQUE INDEX users_email_lower_key ON users (lower(email))</code>.',
    ],
    starter: `-- O índice de hoje guarda o e-mail como foi digitado.
CREATE UNIQUE INDEX users_email_key ON users (email);
`,
    solution: `CREATE UNIQUE INDEX users_email_lower_key
  ON users (lower(email));
`,
    tests: [
      {
        n: 'Plano do login usa o índice',
        check: 'plan',
        target: `SELECT id, name FROM users WHERE lower(email) = 'user4242@exemplo.com'`,
        has: ['Index (Only )?Scan.*\\{Index Cond\\}'],
        hasText: 'um Index Scan com Index Cond',
        not: ['Seq Scan'],
        notText: 'Seq Scan',
      },
      {
        n: 'E-mail gravado com maiúsculas',
        d: 'O usuário 3 se cadastrou como User3@Exemplo.com.',
        check: 'plan',
        target: `SELECT id, name FROM users WHERE lower(email) = 'user3@exemplo.com'`,
        has: ['Index (Only )?Scan.*\\{Index Cond\\}'],
        hasText: 'um Index Scan com Index Cond',
        not: ['Seq Scan'],
        notText: 'Seq Scan',
      },
      {
        n: 'Mesmo e-mail em maiúsculas é recusado',
        check: 'probe',
        expect: '23505',
        sql: `INSERT INTO users VALUES (20001, 'USER1@EXEMPLO.COM', 'Clone', '99999999999', 'SP', NULL, 0, '2026-01-01')`,
      },
      {
        n: 'E-mail novo é aceito',
        check: 'probe',
        expect: 'ok',
        sql: `INSERT INTO users VALUES (20001, 'Novo.Usuario@Exemplo.com', 'Novo', '99999999999', 'SP', NULL, 0, '2026-01-01')`,
      },
      {
        n: 'O login continua achando o usuário',
        check: 'state',
        verify: `SELECT id, name FROM users WHERE lower(email) = 'user3@exemplo.com'`,
      },
    ],
    forbid: [
      { re: 'enable_\\w+', msg: 'Nada de desligar operações do planner: crie o índice certo.' },
    ],
    limit: 8000,
  },
  {
    id: 'indice-parcial',
    mod: 3,
    title: 'A fila de pendentes',
    concept: 'Índice parcial',
    manual: ['c14-4'],
    sp: 'c16, public',
    needs: ['c16'],
    summary: `<p>Das 120 mil vendas, só 2.869 estão <code>pendente</code>, todas entre as 3 mil mais recentes. O processador da fila roda sem parar esta consulta:</p><pre class="q">SELECT id, user_id, total, created_at
FROM sales
WHERE status = 'pendente'
ORDER BY created_at
LIMIT 50;</pre><p>Hoje o plano percorre <code>sales_created_at_idx</code> desde a primeira venda de 2025, descartando 117 mil linhas até achar as pendentes. Crie um índice que só conheça as vendas pendentes e com o qual a consulta não precise de <code>Filter</code> nem de <code>Sort</code>.</p>`,
    hints: [
      'Rode a consulta com <code>EXPLAIN ANALYZE</code> no Experimentar e veja a linha <code>Rows Removed by Filter</code>.',
      'Um índice parcial tem <code>WHERE</code>: só as linhas que satisfazem o predicado entram nele. O planner usa o índice quando a consulta implica o predicado.',
      `<code>CREATE INDEX sales_pending_idx ON sales (created_at) WHERE status = 'pendente'</code>: pequeno, já ordenado por <code>created_at</code> e sem nenhuma venda que não interessa.`,
    ],
    starter: `-- Crie o índice aqui.
CREATE INDEX sales_status_idx ON sales (status);
`,
    solution: `CREATE INDEX sales_pending_idx
  ON sales (created_at)
  WHERE status = 'pendente';
`,
    tests: [
      {
        n: 'Plano usa o índice novo',
        check: 'plan',
        target: `SELECT id, user_id, total, created_at FROM sales WHERE status = 'pendente' ORDER BY created_at LIMIT 50`,
        has: ['Index (Only )?Scan'],
        hasText: 'um Index Scan',
        not: ['sales_created_at_idx', 'Sort', 'Seq Scan', 'Bitmap', '\\{Filter\\}'],
        notText: 'sales_created_at_idx, Sort, Seq Scan, Bitmap nem Filter',
      },
      {
        n: 'O índice é parcial',
        check: 'state',
        verify: `SELECT count(*) AS partial_indexes FROM pg_index i WHERE i.indrelid = 'sales'::regclass AND i.indpred IS NOT NULL AND pg_get_expr(i.indpred, i.indrelid) LIKE '%pendente%'`,
      },
      {
        n: 'Bem menor que o índice completo',
        d: 'Menos de 1/10 do tamanho de sales_created_at_idx.',
        check: 'state',
        verify: `SELECT coalesce(bool_and(pg_relation_size(i.indexrelid) * 10 < pg_relation_size('sales_created_at_idx'::regclass)), false) AS small FROM pg_index i WHERE i.indrelid = 'sales'::regclass AND i.indpred IS NOT NULL`,
      },
      {
        n: 'A fila continua igual',
        check: 'state',
        verify: `SELECT id, user_id, total, created_at FROM sales WHERE status = 'pendente' ORDER BY created_at, id LIMIT 50`,
        ordered: true,
      },
    ],
    forbid: [
      { re: 'enable_\\w+', msg: 'Nada de desligar operações do planner: crie o índice certo.' },
    ],
    limit: 8000,
  },
  {
    id: 'fk-sem-indice',
    mod: 3,
    title: 'A chave estrangeira sem índice',
    concept: 'Índice no lado filho da FK',
    manual: ['c16-8'],
    sp: 'c16, public',
    needs: ['c16'],
    summary: `<p><code>returns.sale_id</code> referencia <code>sales (id)</code>. O PostgreSQL cria índice para a chave primária de <code>sales</code>, mas <b>não</b> para a coluna que a referencia. A tela de suporte lista as devoluções de um usuário:</p><pre class="q">SELECT v.id, v.created_at, d.reason
FROM sales v
JOIN returns d ON d.sale_id = v.id
WHERE v.user_id = 4242;</pre><p>O usuário tem 8 vendas, mas o plano lê as 12 mil devoluções para achar as dele. O mesmo acontece a cada venda apagada, quando a FK confere se sobrou alguma devolução. Crie o índice que falta.</p>`,
    hints: [
      'Rode a consulta no Experimentar: o plano é um <code>Hash Join</code> com <code>Seq Scan on returns</code>. Não há como chegar às devoluções de uma venda sem ler todas.',
      'O join procura devoluções por <code>sale_id</code>, a coluna da FK. Um índice nessa coluna transforma a leitura completa em uma busca por venda.',
      '<code>CREATE INDEX returns_sale_id_idx ON returns (sale_id)</code>. Com ele, o plano vira um <code>Nested Loop</code>: para cada venda do usuário, um <code>Index Scan</code> em <code>returns</code>.',
    ],
    starter: `-- Crie o índice aqui.
CREATE INDEX returns_reason_idx ON returns (reason);
`,
    solution: `CREATE INDEX returns_sale_id_idx ON returns (sale_id);
`,
    tests: [
      {
        n: 'Plano: busca as devoluções pelo índice',
        check: 'plan',
        target: 'SELECT v.id, v.created_at, d.reason FROM sales v JOIN returns d ON d.sale_id = v.id WHERE v.user_id = 4242',
        has: ['Index.*on returns.*\\{Index Cond\\}|Bitmap Index Scan \\[returns'],
        hasText: 'um Index Scan em returns',
        not: ['Seq Scan on returns'],
        notText: 'Seq Scan em returns',
      },
      {
        n: 'Plano: outro usuário',
        check: 'plan',
        target: 'SELECT v.id, v.created_at, d.reason FROM sales v JOIN returns d ON d.sale_id = v.id WHERE v.user_id = 77',
        has: ['Index.*on returns.*\\{Index Cond\\}|Bitmap Index Scan \\[returns'],
        hasText: 'um Index Scan em returns',
        not: ['Seq Scan on returns'],
        notText: 'Seq Scan em returns',
      },
      {
        n: 'A FK tem índice de apoio',
        d: 'A coluna da FK é a primeira coluna de algum índice de returns.',
        check: 'state',
        verify: `SELECT count(*) AS fks_without_index FROM pg_constraint k WHERE k.conrelid = 'returns'::regclass AND k.contype = 'f' AND NOT EXISTS (SELECT 1 FROM pg_index i WHERE i.indrelid = k.conrelid AND i.indkey[0] = k.conkey[1])`,
      },
      {
        n: 'A lista continua igual',
        check: 'state',
        verify: 'SELECT v.id, v.created_at, d.reason FROM sales v JOIN returns d ON d.sale_id = v.id WHERE v.user_id = 4242',
      },
    ],
    forbid: [
      { re: 'enable_\\w+', msg: 'Nada de desligar operações do planner: crie o índice certo.' },
    ],
    limit: 8000,
  },
  {
    id: 'keyset',
    mod: 3,
    title: 'Próxima página sem OFFSET',
    concept: 'Paginação keyset',
    manual: ['c16-5'],
    sp: 'c16, public',
    needs: ['c16'],
    summary: '<p>O app pagina as vendas de 20 em 20, ordenadas por <code>(created_at, id)</code>. Em cada instante há três vendas, então só <code>created_at</code> não basta para saber onde a página parou. Escreva:</p><ul><li>o índice que a paginação precisa (e remova o que ficar redundante);</li><li><code>PREPARE next_page(timestamptz, int) AS …</code>: a página seguinte à linha <code>($1, $2)</code>, com <code>id</code>, <code>created_at</code> e <code>total</code>.</li></ul><p>Os testes rodam <code>EXECUTE next_page(…)</code> com cursores diferentes e conferem o plano, que deve ser um <code>Index Scan</code> sem <code>Sort</code>.</p>',
    hints: [
      'A condição “depois de <code>($1, $2)</code>” na ordem <code>(created_at, id)</code> é a comparação de linhas: <code>WHERE (created_at, id) &gt; ($1, $2)</code>. <code>created_at &gt; $1</code> sozinho pula as vendas empatadas no mesmo instante, e <code>created_at &gt;= $1 AND id &gt; $2</code> perde qualquer venda posterior com id menor.',
      'Para o <code>ORDER BY created_at, id LIMIT 20</code> sair do índice sem ordenar, o índice precisa ser <code>(created_at, id)</code>. A comparação de linhas vira <code>Index Cond</code>.',
      'Com o índice antigo ainda lá, o planner prefere <code>sales_created_at_idx</code> com <code>Incremental Sort</code>. O novo índice cobre tudo que o antigo fazia (<code>created_at</code> é o prefixo), então ele é redundante: <code>DROP INDEX sales_created_at_idx</code>.',
    ],
    starter: `PREPARE next_page(timestamptz, int) AS
SELECT id, created_at, total
FROM sales
WHERE created_at > $1          -- e o id?
ORDER BY created_at, id
LIMIT 20;
-- TODO: o índice
`,
    solution: `CREATE INDEX sales_created_at_id_idx ON sales (created_at, id);
DROP INDEX sales_created_at_idx;

PREPARE next_page(timestamptz, int) AS
SELECT id, created_at, total
FROM sales
WHERE (created_at, id) > ($1, $2)
ORDER BY created_at, id
LIMIT 20;
`,
    tests: [
      { n: 'Primeira página', check: 'state', verify: `EXECUTE next_page('2024-12-31 23:59:59-03', 0)`, ordered: true },
      {
        n: 'Cursor no meio de um empate',
        d: 'A página anterior parou na 1ª das três vendas de 31/10 às 05:42:18.',
        check: 'state',
        verify: `EXECUTE next_page('2025-10-31 05:42:18-03', 99999)`,
        ordered: true,
      },
      {
        n: 'Cursor na última do instante',
        check: 'state',
        verify: `EXECUTE next_page('2025-10-31 05:42:18-03', 100001)`,
        ordered: true,
      },
      {
        n: 'Última página',
        d: 'Faltam só 5 vendas.',
        check: 'state',
        verify: `EXECUTE next_page('2025-12-30 20:53:48-03', 119995)`,
        ordered: true,
      },
      {
        n: 'id fora da ordem do tempo',
        d: 'A venda 5 é reprocessada e passa para 31/10 às 06:00. Ela tem id pequeno e data depois do cursor: precisa aparecer na página.',
        check: 'state',
        setup: `UPDATE sales SET created_at = '2025-10-31 06:00-03' WHERE id = 5;`,
        verify: `EXECUTE next_page('2025-10-31 05:42:18-03', 99999)`,
        ordered: true,
      },
      {
        n: 'A ordem sem a ajuda do índice',
        d: 'Neste cenário o planner não pode usar índice, e as três vendas de cada instante chegam fora de ordem. Só o ORDER BY garante a ordem dentro do empate.',
        check: 'state',
        setup: 'UPDATE sales SET total = total WHERE id BETWEEN 100000 AND 100030 AND id % 3 = 0; SET LOCAL enable_indexscan = off; SET LOCAL enable_indexonlyscan = off; SET LOCAL enable_bitmapscan = off;',
        verify: `EXECUTE next_page('2025-10-31 05:42:18-03', 99999)`,
        ordered: true,
      },
      {
        n: 'Plano: Index Scan direto no cursor',
        d: 'O cursor precisa virar Index Cond: o índice começa a ler exatamente onde a página anterior parou, sem Filter descartando as linhas de antes.',
        check: 'plan',
        target: `EXECUTE next_page('2025-10-31 05:42:18-03', 99999)`,
        has: ['Index (Only )?Scan.*\\{Index Cond\\}'],
        hasText: 'um Index Scan com Index Cond',
        not: ['Sort', 'Seq Scan', '\\{Filter\\}'],
        notText: 'Sort, Seq Scan nem Filter',
      },
    ],
    forbid: [
      { re: 'enable_\\w+', msg: 'Nada de desligar operações do planner.' },
      { re: '\\bOFFSET\\b', msg: 'A ideia é não usar OFFSET.' },
    ],
    limit: 8000,
  },
];
