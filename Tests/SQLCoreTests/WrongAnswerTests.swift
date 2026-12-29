import Foundation
import Testing
@testable import SQLCore
import LearnCore

/// Respostas erradas mas plausíveis, uma ou mais por exercício do playground: o erro que o
/// exercício existe para ensinar e o deslize mais comum ao lado dele. Cada uma precisa ser
/// recusada por pelo menos um teste; se alguma passar, os testes do exercício estão frouxos.
enum WrongAnswers {
    static let playground: [String: [String]] = [
        "estoque-baixo": [
            "SELECT nome, estoque, preco FROM produtos WHERE ativo AND estoque <= 20 ORDER BY estoque, nome;",
            "SELECT nome, estoque, preco FROM produtos WHERE estoque < 20 ORDER BY estoque, nome;",
            "SELECT nome, estoque, preco FROM produtos WHERE ativo AND estoque < 20 ORDER BY estoque, nome DESC;",
        ],
        "cupom-null": [
            "SELECT id, cupom FROM pedidos WHERE status = 'pendente' AND cupom <> 'BEMVINDO10' ORDER BY id;",
            "SELECT id, cupom FROM pedidos WHERE status = 'pendente' AND cupom IS NULL ORDER BY id;",
        ],
        "itens-dezembro": [
            """
            SELECT p.id AS pedido_id, c.nome AS cliente, pr.nome AS produto, i.quantidade
            FROM pedidos p JOIN clientes c ON c.id = p.cliente_id
            JOIN itens_pedido i ON i.pedido_id = p.id JOIN produtos pr ON pr.id = i.produto_id
            WHERE p.criado_em BETWEEN '2025-12-01' AND '2025-12-31'
            ORDER BY pedido_id, produto;
            """,
            """
            SELECT p.id AS pedido_id, c.nome AS cliente, pr.nome AS produto, i.quantidade
            FROM pedidos p JOIN clientes c ON c.id = p.cliente_id
            JOIN itens_pedido i ON i.pedido_id = p.id JOIN produtos pr ON pr.id = i.produto_id
            WHERE p.criado_em >= '2025-12-01' AND p.criado_em <= '2026-01-01'
            ORDER BY pedido_id, produto;
            """,
            """
            SELECT p.id AS pedido_id, c.nome AS cliente, pr.nome AS produto, i.quantidade
            FROM pedidos p JOIN clientes c ON c.id = p.cliente_id
            JOIN itens_pedido i ON i.pedido_id = p.id JOIN produtos pr ON pr.id = i.produto_id
            WHERE extract(month FROM p.criado_em AT TIME ZONE 'UTC') = 12
              AND extract(year FROM p.criado_em AT TIME ZONE 'UTC') = 2025
            ORDER BY pedido_id, produto;
            """,
        ],
        "faturamento-categoria": [
            """
            SELECT c.nome AS categoria, sum(i.quantidade * i.preco_unitario) AS faturamento
            FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id
            JOIN produtos pr ON pr.id = i.produto_id JOIN categorias c ON c.id = pr.categoria_id
            WHERE p.status = 'entregue'
            GROUP BY c.nome HAVING sum(i.quantidade * i.preco_unitario) >= 20000
            ORDER BY faturamento DESC;
            """,
            """
            SELECT c.nome AS categoria, sum(i.quantidade * i.preco_unitario) AS faturamento
            FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id
            JOIN produtos pr ON pr.id = i.produto_id JOIN categorias c ON c.id = pr.categoria_id
            WHERE p.status <> 'cancelado'
            GROUP BY c.nome HAVING sum(i.quantidade * i.preco_unitario) > 20000
            ORDER BY faturamento DESC;
            """,
            """
            SELECT c.nome AS categoria, sum(i.quantidade * pr.preco) AS faturamento
            FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id
            JOIN produtos pr ON pr.id = i.produto_id JOIN categorias c ON c.id = pr.categoria_id
            WHERE p.status = 'entregue'
            GROUP BY c.nome HAVING sum(i.quantidade * pr.preco) > 20000
            ORDER BY faturamento DESC;
            """,
        ],
        "painel-mensal": [
            """
            SELECT date_trunc('month', criado_em)::date AS mes, count(*) AS pedidos,
                   count(status = 'entregue') AS entregues, count(status = 'cancelado') AS cancelados,
                   round(100.0 * count(status = 'cancelado') / count(*), 1) AS taxa_cancelamento
            FROM pedidos WHERE criado_em >= '2025-01-01' AND criado_em < '2026-01-01'
            GROUP BY 1 ORDER BY 1;
            """,
            """
            SELECT date_trunc('month', criado_em)::date AS mes, count(*) AS pedidos,
                   count(*) FILTER (WHERE status = 'entregue') AS entregues,
                   count(*) FILTER (WHERE status = 'cancelado') AS cancelados,
                   round(100 * count(*) FILTER (WHERE status = 'cancelado') / count(*), 1) AS taxa_cancelamento
            FROM pedidos WHERE criado_em >= '2025-01-01' AND criado_em < '2026-01-01'
            GROUP BY 1 ORDER BY 1;
            """,
            """
            SELECT date_trunc('month', criado_em)::date AS mes, count(*) AS pedidos,
                   count(*) FILTER (WHERE status = 'entregue') AS entregues,
                   count(*) FILTER (WHERE status = 'cancelado') AS cancelados,
                   round(100.0 * count(*) FILTER (WHERE status = 'cancelado') / count(*), 1) AS taxa_cancelamento
            FROM pedidos
            GROUP BY 1 ORDER BY 1;
            """,
            """
            SELECT date_trunc('month', criado_em)::date AS mes, count(*) AS pedidos,
                   count(*) FILTER (WHERE status = 'entregue') AS entregues,
                   count(*) FILTER (WHERE status = 'cancelado') AS cancelados,
                   round(100.0 * count(*) FILTER (WHERE status = 'cancelado') / count(*), 1) AS taxa_cancelamento
            FROM pedidos WHERE criado_em BETWEEN '2025-01-01' AND '2025-12-31'
            GROUP BY 1 ORDER BY 1;
            """,
            """
            SELECT date_trunc('month', criado_em)::date AS mes, count(*) AS pedidos,
                   count(*) FILTER (WHERE status = 'entregue') AS entregues,
                   count(*) FILTER (WHERE status = 'cancelado') AS cancelados,
                   round(100.0 * count(*) FILTER (WHERE status = 'cancelado') / count(*), 1) AS taxa_cancelamento
            FROM pedidos WHERE criado_em BETWEEN '2025-01-01' AND '2025-12-31 23:59:59'
            GROUP BY 1 ORDER BY 1;
            """,
        ],
        "pedidos-por-cliente": [
            """
            SELECT c.id AS cliente_id, c.nome, count(*) AS pedidos
            FROM clientes c LEFT JOIN pedidos p ON p.cliente_id = c.id AND p.status <> 'cancelado'
            GROUP BY c.id, c.nome;
            """,
            """
            SELECT c.id AS cliente_id, c.nome, count(p.id) AS pedidos
            FROM clientes c LEFT JOIN pedidos p ON p.cliente_id = c.id
            WHERE p.status <> 'cancelado'
            GROUP BY c.id, c.nome;
            """,
        ],
        "contagem-dupla": [
            """
            SELECT p.id AS pedido_id, sum(i.quantidade) AS itens, coalesce(sum(pg.valor), 0) AS pago
            FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
            LEFT JOIN pagamentos pg ON pg.pedido_id = p.id
            WHERE p.status = 'entregue' GROUP BY p.id;
            """,
            """
            SELECT p.id AS pedido_id, i.itens, pg.pago
            FROM pedidos p
            JOIN (SELECT pedido_id, sum(quantidade) AS itens FROM itens_pedido GROUP BY pedido_id) i ON i.pedido_id = p.id
            JOIN (SELECT pedido_id, sum(valor) AS pago FROM pagamentos GROUP BY pedido_id) pg ON pg.pedido_id = p.id
            WHERE p.status = 'entregue';
            """,
        ],
        "nunca-indicaram": [
            """
            SELECT c.id, c.nome FROM clientes c
            WHERE EXISTS (SELECT 1 FROM pedidos p WHERE p.cliente_id = c.id AND p.status <> 'cancelado')
              AND c.id NOT IN (SELECT indicado_por FROM clientes)
            ORDER BY c.id;
            """,
            """
            SELECT c.id, c.nome FROM clientes c
            WHERE EXISTS (SELECT 1 FROM pedidos p WHERE p.cliente_id = c.id)
              AND NOT EXISTS (SELECT 1 FROM clientes x WHERE x.indicado_por = c.id)
            ORDER BY c.id;
            """,
            """
            SELECT c.id, c.nome FROM clientes c
            WHERE NOT EXISTS (SELECT 1 FROM clientes x WHERE x.indicado_por = c.id)
            ORDER BY c.id;
            """,
        ],
        "ultima-avaliacao": [
            """
            SELECT produto_id, max(nota) AS nota, max(criado_em) AS criado_em, max(cliente_id) AS cliente_id
            FROM avaliacoes GROUP BY produto_id ORDER BY produto_id;
            """,
            """
            SELECT DISTINCT ON (produto_id) produto_id, nota, criado_em, cliente_id
            FROM avaliacoes ORDER BY produto_id, criado_em DESC, id;
            """,
            """
            SELECT DISTINCT ON (produto_id) produto_id, nota, criado_em, cliente_id
            FROM avaliacoes ORDER BY produto_id, criado_em DESC;
            """,
            """
            SELECT produto_id, nota, criado_em, cliente_id FROM (
              SELECT *, row_number() OVER (PARTITION BY produto_id ORDER BY criado_em DESC) AS n FROM avaliacoes) x
            WHERE n = 1 ORDER BY produto_id;
            """,
        ],
        "acima-da-media": [
            """
            SELECT p.nome, p.categoria_id, p.preco,
                   round((SELECT avg(x.preco) FROM produtos x WHERE x.categoria_id = p.categoria_id), 2) AS media_categoria
            FROM produtos p
            WHERE p.preco >= (SELECT avg(x.preco) FROM produtos x WHERE x.categoria_id = p.categoria_id);
            """,
            """
            SELECT p.nome, p.categoria_id, p.preco, round((SELECT avg(preco) FROM produtos), 2) AS media_categoria
            FROM produtos p WHERE p.preco > (SELECT avg(preco) FROM produtos);
            """,
            """
            SELECT p.nome, p.categoria_id, p.preco,
                   round((SELECT avg(x.preco) FROM produtos x WHERE x.categoria_id = p.categoria_id AND x.ativo), 2) AS media_categoria
            FROM produtos p
            WHERE p.preco > (SELECT avg(x.preco) FROM produtos x WHERE x.categoria_id = p.categoria_id AND x.ativo);
            """,
        ],
        "acima-do-ticket": [
            """
            WITH gasto AS (
              SELECT p.cliente_id, sum(i.quantidade * i.preco_unitario) AS gasto
              FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
              WHERE p.status = 'entregue' GROUP BY p.cliente_id)
            SELECT g.cliente_id, c.nome, g.gasto FROM gasto g JOIN clientes c ON c.id = g.cliente_id
            WHERE g.gasto > (SELECT sum(gasto) / (SELECT count(*) FROM clientes) FROM gasto)
            ORDER BY g.gasto DESC;
            """,
            """
            WITH gasto AS (
              SELECT p.cliente_id, sum(i.quantidade * i.preco_unitario) AS gasto
              FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
              GROUP BY p.cliente_id)
            SELECT g.cliente_id, c.nome, g.gasto FROM gasto g JOIN clientes c ON c.id = g.cliente_id
            WHERE g.gasto > (SELECT avg(gasto) FROM gasto)
            ORDER BY g.gasto DESC;
            """,
        ],
        "top-vendidos": [
            """
            WITH vendas AS (
              SELECT pr.categoria_id, pr.nome AS produto, sum(i.quantidade) AS vendidos,
                     dense_rank() OVER (PARTITION BY pr.categoria_id ORDER BY sum(i.quantidade) DESC) AS posicao
              FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id JOIN produtos pr ON pr.id = i.produto_id
              WHERE p.status <> 'cancelado' GROUP BY pr.categoria_id, pr.nome)
            SELECT categoria_id, produto, vendidos, posicao FROM vendas WHERE posicao <= 2
            ORDER BY categoria_id, posicao, produto;
            """,
            """
            WITH vendas AS (
              SELECT pr.categoria_id, pr.nome AS produto, sum(i.quantidade) AS vendidos,
                     row_number() OVER (PARTITION BY pr.categoria_id ORDER BY sum(i.quantidade) DESC) AS posicao
              FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id JOIN produtos pr ON pr.id = i.produto_id
              WHERE p.status <> 'cancelado' GROUP BY pr.categoria_id, pr.nome)
            SELECT categoria_id, produto, vendidos, posicao FROM vendas WHERE posicao <= 2
            ORDER BY categoria_id, posicao, produto;
            """,
            """
            WITH vendas AS (
              SELECT pr.categoria_id, pr.nome AS produto, sum(i.quantidade) AS vendidos,
                     rank() OVER (PARTITION BY pr.categoria_id ORDER BY sum(i.quantidade) DESC) AS posicao
              FROM itens_pedido i JOIN produtos pr ON pr.id = i.produto_id
              GROUP BY pr.categoria_id, pr.nome)
            SELECT categoria_id, produto, vendidos, posicao FROM vendas WHERE posicao <= 2
            ORDER BY categoria_id, posicao, produto;
            """,
        ],
        "receita-mensal": [
            """
            WITH receita AS (
              SELECT date_trunc('month', p.criado_em)::date AS mes, sum(i.quantidade * i.preco_unitario) AS receita
              FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
              WHERE p.status <> 'cancelado' AND p.criado_em >= '2025-01-01' AND p.criado_em < '2026-01-01'
              GROUP BY 1)
            SELECT mes, receita, sum(receita) OVER (ORDER BY mes) AS acumulada,
                   receita - lag(receita) OVER (ORDER BY mes) AS variacao
            FROM receita ORDER BY mes;
            """,
            """
            WITH meses AS (
              SELECT m::date AS mes FROM generate_series(date '2025-01-01', date '2025-12-01', interval '1 month') AS m
            ), receita AS (
              SELECT date_trunc('month', p.criado_em)::date AS mes, sum(i.quantidade * i.preco_unitario) AS receita
              FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
              WHERE p.status <> 'cancelado' GROUP BY 1)
            SELECT m.mes, r.receita, sum(r.receita) OVER (ORDER BY m.mes) AS acumulada,
                   r.receita - lag(r.receita) OVER (ORDER BY m.mes) AS variacao
            FROM meses m LEFT JOIN receita r USING (mes) ORDER BY m.mes;
            """,
            """
            WITH meses AS (
              SELECT m::date AS mes FROM generate_series(date '2025-01-01', date '2025-12-01', interval '1 month') AS m
            ), receita AS (
              SELECT date_trunc('month', p.criado_em)::date AS mes, sum(i.quantidade * i.preco_unitario) AS receita
              FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
              WHERE p.status <> 'cancelado' AND p.criado_em BETWEEN '2025-01-01' AND '2025-12-31'
              GROUP BY 1
            ), base AS (
              SELECT m.mes, coalesce(r.receita, 0) AS receita FROM meses m LEFT JOIN receita r USING (mes))
            SELECT mes, receita, sum(receita) OVER (ORDER BY mes) AS acumulada,
                   receita - lag(receita) OVER (ORDER BY mes) AS variacao
            FROM base ORDER BY mes;
            """,
            """
            WITH meses AS (
              SELECT m::date AS mes FROM generate_series(date '2025-01-01', date '2025-12-01', interval '1 month') AS m
            ), receita AS (
              SELECT date_trunc('month', p.criado_em)::date AS mes, sum(i.quantidade * i.preco_unitario) AS receita
              FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
              WHERE p.status <> 'cancelado' AND p.criado_em BETWEEN '2025-01-01' AND '2025-12-31 23:59:59'
              GROUP BY 1
            ), base AS (
              SELECT m.mes, coalesce(r.receita, 0) AS receita FROM meses m LEFT JOIN receita r USING (mes))
            SELECT mes, receita, sum(receita) OVER (ORDER BY mes) AS acumulada,
                   receita - lag(receita) OVER (ORDER BY mes) AS variacao
            FROM base ORDER BY mes;
            """,
        ],
        "janela-7-dias": [
            """
            WITH diario AS (
              SELECT p.criado_em::date AS dia, sum(i.quantidade * i.preco_unitario) AS receita
              FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
              WHERE p.status <> 'cancelado' GROUP BY 1)
            SELECT dia, receita, sum(receita) OVER (ORDER BY dia ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS receita_7d
            FROM diario ORDER BY dia;
            """,
            """
            WITH diario AS (
              SELECT p.criado_em::date AS dia, sum(i.quantidade * i.preco_unitario) AS receita
              FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
              WHERE p.status <> 'cancelado' GROUP BY 1)
            SELECT dia, receita,
                   sum(receita) OVER (ORDER BY dia RANGE BETWEEN interval '7 days' PRECEDING AND CURRENT ROW) AS receita_7d
            FROM diario ORDER BY dia;
            """,
        ],
        "subtotais": [
            """
            SELECT coalesce(c.uf, 'TOTAL') AS uf, coalesce(p.status, 'TOTAL') AS status, count(*) AS pedidos
            FROM pedidos p JOIN clientes c ON c.id = p.cliente_id
            WHERE p.status <> 'cancelado' GROUP BY ROLLUP (c.uf, p.status);
            """,
            """
            SELECT CASE WHEN GROUPING(c.uf) = 1 THEN 'TOTAL' ELSE c.uf END AS uf,
                   CASE WHEN GROUPING(p.status) = 1 THEN 'TOTAL' ELSE p.status END AS status, count(*) AS pedidos
            FROM pedidos p JOIN clientes c ON c.id = p.cliente_id
            WHERE p.status <> 'cancelado' GROUP BY CUBE (c.uf, p.status);
            """,
        ],
        "organograma": [
            """
            WITH RECURSIVE organograma AS (
              SELECT id, nome, 0 AS nivel, nome AS caminho FROM funcionarios WHERE gerente_id IS NULL
              UNION ALL
              SELECT f.id, f.nome, o.nivel + 1, o.caminho || ' > ' || f.nome
              FROM funcionarios f JOIN organograma o ON f.gerente_id = o.id)
            SELECT id, nome, nivel, caminho FROM organograma ORDER BY caminho;
            """,
            """
            SELECT f.id, f.nome, CASE WHEN g.id IS NULL THEN 1 ELSE 2 END AS nivel,
                   coalesce(g.nome || ' > ', '') || f.nome AS caminho
            FROM funcionarios f LEFT JOIN funcionarios g ON g.id = f.gerente_id ORDER BY caminho;
            """,
        ],
        "cadeia-indicacoes": [
            """
            WITH RECURSIVE acima AS (
              SELECT c.id AS cliente_id, c.nome, c.indicado_por, 1 AS distancia
              FROM clientes c WHERE c.id = (SELECT indicado_por FROM clientes WHERE id = 24)
              UNION
              SELECT c.id, c.nome, c.indicado_por, a.distancia + 1
              FROM clientes c JOIN acima a ON c.id = a.indicado_por)
            SELECT cliente_id, nome, distancia FROM acima ORDER BY distancia;
            """,
            """
            WITH RECURSIVE acima AS (
              SELECT c.id AS cliente_id, c.nome, c.indicado_por, 0 AS distancia FROM clientes c WHERE c.id = 24
              UNION ALL
              SELECT c.id, c.nome, c.indicado_por, a.distancia + 1
              FROM clientes c JOIN acima a ON c.id = a.indicado_por
            ) CYCLE cliente_id SET em_ciclo USING caminho
            SELECT cliente_id, nome, distancia FROM acima WHERE NOT em_ciclo ORDER BY distancia;
            """,
            """
            WITH RECURSIVE acima AS (
              SELECT c.id AS cliente_id, c.nome, c.indicado_por, 1 AS distancia
              FROM clientes c WHERE c.id = (SELECT indicado_por FROM clientes WHERE id = 24)
              UNION ALL
              SELECT c.id, c.nome, c.indicado_por, a.distancia + 1
              FROM clientes c JOIN acima a ON c.id = a.indicado_por WHERE a.distancia < 4)
            SELECT cliente_id, nome, min(distancia) AS distancia
            FROM acima GROUP BY cliente_id, nome ORDER BY distancia;
            """,
        ],
        "ultimos-pedidos": [
            """
            SELECT cliente_id, pedido_id, criado_em, total FROM (
              SELECT p.cliente_id, p.id AS pedido_id, p.criado_em, sum(i.quantidade * i.preco_unitario) AS total,
                     row_number() OVER (PARTITION BY p.cliente_id ORDER BY p.criado_em DESC) AS n
              FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
              GROUP BY p.cliente_id, p.id, p.criado_em) x
            WHERE n <= 2 ORDER BY cliente_id, criado_em DESC;
            """,
            """
            SELECT cliente_id, pedido_id, criado_em, total FROM (
              SELECT p.cliente_id, p.id AS pedido_id, p.criado_em,
                     (SELECT sum(quantidade * preco_unitario) FROM itens_pedido WHERE pedido_id = p.id) AS total,
                     row_number() OVER (PARTITION BY p.cliente_id ORDER BY p.criado_em DESC) AS n
              FROM pedidos p) x
            WHERE n <= 2 ORDER BY cliente_id, criado_em DESC;
            """,
            """
            SELECT c.id AS cliente_id, p.id AS pedido_id, p.criado_em, t.total
            FROM clientes c
            CROSS JOIN LATERAL (SELECT id, criado_em FROM pedidos WHERE cliente_id = c.id ORDER BY criado_em DESC LIMIT 2) p
            CROSS JOIN LATERAL (SELECT coalesce(sum(quantidade), 0) AS total FROM itens_pedido WHERE pedido_id = p.id) t
            ORDER BY cliente_id, criado_em DESC;
            """,
        ],
        "livros-longos": [
            """
            SELECT nome, atributos ->> 'autor' AS autor, (atributos ->> 'paginas')::int AS paginas
            FROM produtos WHERE atributos ->> 'paginas' > '350' AND NOT tags @> ARRAY['classico']
            ORDER BY paginas DESC;
            """,
            """
            SELECT nome, atributos ->> 'autor' AS autor, (atributos ->> 'paginas')::int AS paginas
            FROM produtos WHERE (atributos ->> 'paginas')::int > 350
            ORDER BY paginas DESC;
            """,
            """
            SELECT nome, atributos ->> 'autor' AS autor, (atributos ->> 'paginas')::int AS paginas
            FROM produtos WHERE (atributos ->> 'paginas')::int >= 350 AND NOT tags @> ARRAY['classico']
            ORDER BY paginas DESC;
            """,
        ],
        "meses-seguidos": [
            """
            WITH ilhas AS (
              SELECT cliente_id, date_trunc('month', criado_em)::date AS mes,
                     date_trunc('month', criado_em)::date
                       - (row_number() OVER (PARTITION BY cliente_id ORDER BY criado_em)) * interval '1 month' AS chave
              FROM pedidos WHERE status <> 'cancelado')
            SELECT cliente_id, min(mes) AS inicio, max(mes) AS fim, count(*) AS meses
            FROM ilhas GROUP BY cliente_id, chave HAVING count(*) >= 3
            ORDER BY meses DESC, cliente_id, inicio;
            """,
            """
            WITH m AS (
              SELECT DISTINCT cliente_id, date_trunc('month', criado_em)::date AS mes
              FROM pedidos WHERE status <> 'cancelado')
            SELECT cliente_id, min(mes) AS inicio, max(mes) AS fim, count(*) AS meses
            FROM m GROUP BY cliente_id HAVING count(*) >= 3
            ORDER BY meses DESC, cliente_id, inicio;
            """,
            """
            WITH m AS (
              SELECT DISTINCT cliente_id, date_trunc('month', criado_em)::date AS mes
              FROM pedidos WHERE status <> 'cancelado'
            ), ilhas AS (
              SELECT cliente_id, mes,
                     extract(month FROM mes) - row_number() OVER (PARTITION BY cliente_id ORDER BY mes) AS chave
              FROM m)
            SELECT cliente_id, min(mes) AS inicio, max(mes) AS fim, count(*) AS meses
            FROM ilhas GROUP BY cliente_id, chave HAVING count(*) >= 3
            ORDER BY meses DESC, cliente_id, inicio;
            """,
        ],
        "cobrar-pendentes": [
            """
            INSERT INTO pagamentos (id, pedido_id, metodo, valor, pago_em)
            SELECT (SELECT count(*) FROM pagamentos) + row_number() OVER (ORDER BY p.id),
                   p.id, 'pix', sum(i.quantidade * i.preco_unitario), NULL
            FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
            WHERE p.status = 'pendente' AND NOT EXISTS (SELECT 1 FROM pagamentos x WHERE x.pedido_id = p.id)
            GROUP BY p.id RETURNING id, pedido_id, valor;
            """,
            """
            INSERT INTO pagamentos (id, pedido_id, metodo, valor, pago_em)
            SELECT (SELECT max(id) FROM pagamentos) + row_number() OVER (ORDER BY p.id),
                   p.id, 'pix', sum(i.quantidade * i.preco_unitario), NULL
            FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
            WHERE p.status = 'pendente'
            GROUP BY p.id RETURNING id, pedido_id, valor;
            """,
            """
            INSERT INTO pagamentos (id, pedido_id, metodo, valor, pago_em)
            SELECT (SELECT max(id) FROM pagamentos) + row_number() OVER (ORDER BY p.id),
                   p.id, 'pix', sum(i.quantidade * i.preco_unitario), now()
            FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id
            WHERE p.status = 'pendente' AND NOT EXISTS (SELECT 1 FROM pagamentos x WHERE x.pedido_id = p.id)
            GROUP BY p.id RETURNING id, pedido_id, valor;
            """,
        ],
        "baixar-estoque": [
            """
            UPDATE produtos pr SET estoque = pr.estoque - v.vendidos
            FROM (SELECT i.produto_id, sum(i.quantidade) AS vendidos
                  FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id
                  WHERE p.status = 'pago' GROUP BY i.produto_id) v
            WHERE v.produto_id = pr.id;
            """,
            """
            UPDATE produtos pr SET estoque = greatest(pr.estoque - i.quantidade, 0)
            FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id
            WHERE p.status = 'pago' AND i.produto_id = pr.id;
            """,
        ],
        "arquivar-avaliacoes": [
            """
            INSERT INTO avaliacoes_arquivo (id, produto_id, nota)
            SELECT id, produto_id, nota FROM avaliacoes WHERE nota <= 2 AND criado_em < '2025-07-01';
            DELETE FROM avaliacoes WHERE nota <= 2 AND criado_em < '2025-07-01';
            """,
            """
            WITH apagadas AS (
              DELETE FROM avaliacoes WHERE nota <= 2 AND criado_em <= '2025-07-01' RETURNING id, produto_id, nota)
            INSERT INTO avaliacoes_arquivo (id, produto_id, nota) SELECT id, produto_id, nota FROM apagadas;
            """,
            """
            WITH apagadas AS (
              DELETE FROM avaliacoes WHERE nota < 2 AND criado_em < '2025-07-01' RETURNING id, produto_id, nota)
            INSERT INTO avaliacoes_arquivo (id, produto_id, nota) SELECT id, produto_id, nota FROM apagadas;
            """,
        ],
        "upsert-vendas": [
            """
            INSERT INTO vendas_produto (produto_id, unidades, atualizado_em)
            SELECT i.produto_id, sum(i.quantidade), date '2025-12-31'
            FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id
            WHERE p.criado_em >= '2025-12-01' AND p.criado_em < '2026-01-01' AND p.status <> 'cancelado'
            GROUP BY i.produto_id
            ON CONFLICT (produto_id) DO UPDATE
            SET unidades = EXCLUDED.unidades, atualizado_em = EXCLUDED.atualizado_em;
            """,
            """
            INSERT INTO vendas_produto (produto_id, unidades, atualizado_em)
            SELECT i.produto_id, sum(i.quantidade), date '2025-12-31'
            FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id
            WHERE p.criado_em >= '2025-12-01' AND p.criado_em < '2026-01-01'
            GROUP BY i.produto_id
            ON CONFLICT (produto_id) DO UPDATE
            SET unidades = vendas_produto.unidades + EXCLUDED.unidades, atualizado_em = EXCLUDED.atualizado_em;
            """,
            """
            INSERT INTO vendas_produto (produto_id, unidades, atualizado_em)
            SELECT i.produto_id, sum(i.quantidade), date '2025-12-31'
            FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id
            WHERE p.criado_em >= '2025-12-01' AND p.criado_em < '2026-01-01' AND p.status <> 'cancelado'
            GROUP BY i.produto_id
            ON CONFLICT (produto_id) DO NOTHING;
            """,
            """
            INSERT INTO vendas_produto (produto_id, unidades, atualizado_em)
            SELECT i.produto_id, sum(i.quantidade), date '2025-12-31'
            FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id
            WHERE p.criado_em BETWEEN '2025-12-01' AND '2025-12-31' AND p.status <> 'cancelado'
            GROUP BY i.produto_id
            ON CONFLICT (produto_id) DO UPDATE
            SET unidades = vendas_produto.unidades + EXCLUDED.unidades, atualizado_em = EXCLUDED.atualizado_em;
            """,
            """
            INSERT INTO vendas_produto (produto_id, unidades, atualizado_em)
            SELECT i.produto_id, sum(i.quantidade), date '2025-12-31'
            FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id
            WHERE p.criado_em BETWEEN '2025-12-01' AND '2025-12-31 23:59:59' AND p.status <> 'cancelado'
            GROUP BY i.produto_id
            ON CONFLICT (produto_id) DO UPDATE
            SET unidades = vendas_produto.unidades + EXCLUDED.unidades, atualizado_em = EXCLUDED.atualizado_em;
            """,
        ],
        "sincronizar-catalogo": [
            """
            MERGE INTO produtos p USING feed_livros f ON f.produto_id = p.id
            WHEN MATCHED THEN UPDATE SET preco = f.preco, estoque = f.estoque
            WHEN NOT MATCHED THEN INSERT (id, nome, categoria_id, preco, estoque)
              VALUES (f.produto_id, f.nome, f.categoria_id, f.preco, f.estoque)
            WHEN NOT MATCHED BY SOURCE AND p.categoria_id IN (12, 13) AND p.ativo THEN UPDATE SET ativo = false
            RETURNING merge_action() AS acao, p.id;
            """,
            """
            MERGE INTO produtos p USING feed_livros f ON f.produto_id = p.id
            WHEN MATCHED AND (p.preco, p.estoque) IS DISTINCT FROM (f.preco, f.estoque) THEN
              UPDATE SET preco = f.preco, estoque = f.estoque
            WHEN NOT MATCHED THEN INSERT (id, nome, categoria_id, preco, estoque)
              VALUES (f.produto_id, f.nome, f.categoria_id, f.preco, f.estoque)
            WHEN NOT MATCHED BY SOURCE AND p.ativo THEN UPDATE SET ativo = false
            RETURNING merge_action() AS acao, p.id;
            """,
            """
            MERGE INTO produtos p USING feed_livros f ON f.produto_id = p.id
            WHEN MATCHED AND (p.preco, p.estoque) IS DISTINCT FROM (f.preco, f.estoque) THEN
              UPDATE SET preco = f.preco, estoque = f.estoque
            WHEN NOT MATCHED THEN INSERT (id, nome, categoria_id, preco, estoque)
              VALUES (f.produto_id, f.nome, f.categoria_id, f.preco, f.estoque)
            WHEN NOT MATCHED BY SOURCE AND p.categoria_id IN (12, 13) THEN UPDATE SET ativo = false
            RETURNING merge_action() AS acao, p.id;
            """,
        ],
        "tabela-cupons": [
            """
            CREATE TABLE cupons (
              codigo text NOT NULL UNIQUE, desconto_pct int NOT NULL CHECK (desconto_pct BETWEEN 1 AND 90),
              valido_de date NOT NULL, valido_ate date NOT NULL, uso_maximo int CHECK (uso_maximo > 0),
              categoria_id int REFERENCES categorias (id), CHECK (valido_ate > valido_de));
            """,
            """
            CREATE TABLE cupons (
              codigo text NOT NULL, desconto_pct int NOT NULL CHECK (desconto_pct BETWEEN 1 AND 90),
              valido_de date NOT NULL, valido_ate date NOT NULL, uso_maximo int CHECK (uso_maximo > 0),
              categoria_id int REFERENCES categorias (id), CHECK (valido_ate >= valido_de));
            CREATE UNIQUE INDEX cupons_codigo_key ON cupons (lower(codigo));
            """,
            """
            CREATE TABLE cupons (
              codigo text NOT NULL, desconto_pct int CHECK (desconto_pct > 0 AND desconto_pct < 90),
              valido_de date NOT NULL, valido_ate date NOT NULL, uso_maximo int CHECK (uso_maximo > 0),
              categoria_id int REFERENCES categorias (id), CHECK (valido_ate > valido_de));
            CREATE UNIQUE INDEX cupons_codigo_key ON cupons (lower(codigo));
            """,
        ],
        "reservas-sala": [
            """
            CREATE TABLE reservas (
              id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, sala int NOT NULL,
              funcionario_id int NOT NULL REFERENCES funcionarios (id), periodo tstzrange NOT NULL,
              CHECK (NOT isempty(periodo) AND NOT lower_inf(periodo) AND NOT upper_inf(periodo)),
              EXCLUDE USING gist (periodo WITH &&));
            """,
            """
            CREATE TABLE reservas (
              id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, sala int NOT NULL,
              funcionario_id int NOT NULL REFERENCES funcionarios (id), periodo tstzrange NOT NULL,
              EXCLUDE USING gist (sala WITH =, periodo WITH &&));
            """,
            """
            CREATE TABLE reservas (
              id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, sala int NOT NULL,
              funcionario_id int NOT NULL REFERENCES funcionarios (id), periodo tstzrange NOT NULL,
              CHECK (NOT isempty(periodo) AND NOT lower_inf(periodo) AND NOT upper_inf(periodo)),
              UNIQUE (sala, periodo));
            """,
            """
            CREATE TABLE reservas (
              id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, sala int,
              funcionario_id int NOT NULL REFERENCES funcionarios (id), periodo tstzrange NOT NULL,
              CHECK (NOT isempty(periodo) AND NOT lower_inf(periodo) AND NOT upper_inf(periodo)),
              EXCLUDE USING gist (sala WITH =, periodo WITH &&));
            """,
            """
            CREATE TABLE reservas (
              id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, sala int NOT NULL,
              funcionario_id int REFERENCES funcionarios (id), periodo tstzrange NOT NULL,
              CHECK (NOT isempty(periodo) AND NOT lower_inf(periodo) AND NOT upper_inf(periodo)),
              EXCLUDE USING gist (sala WITH =, periodo WITH &&));
            """,
        ],
        "tags-normalizadas": [
            """
            CREATE TABLE tags (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, nome text NOT NULL UNIQUE);
            CREATE TABLE produto_tags (
              produto_id int NOT NULL REFERENCES produtos (id), tag_id int NOT NULL REFERENCES tags (id));
            INSERT INTO tags (nome) SELECT DISTINCT unnest(tags) FROM produtos;
            INSERT INTO produto_tags (produto_id, tag_id)
            SELECT p.id, t.id FROM produtos p CROSS JOIN LATERAL unnest(p.tags) AS u(nome) JOIN tags t ON t.nome = u.nome;
            """,
            """
            CREATE TABLE tags (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, nome text NOT NULL);
            CREATE TABLE produto_tags (
              produto_id int NOT NULL REFERENCES produtos (id), tag_id int NOT NULL REFERENCES tags (id),
              PRIMARY KEY (produto_id, tag_id));
            INSERT INTO tags (nome) SELECT DISTINCT unnest(tags) FROM produtos;
            INSERT INTO produto_tags (produto_id, tag_id)
            SELECT DISTINCT p.id, t.id FROM produtos p CROSS JOIN LATERAL unnest(p.tags) AS u(nome) JOIN tags t ON t.nome = u.nome;
            """,
            """
            CREATE TABLE tags (id int PRIMARY KEY, nome text NOT NULL UNIQUE);
            CREATE TABLE produto_tags (
              produto_id int NOT NULL REFERENCES produtos (id), tag_id int NOT NULL REFERENCES tags (id),
              PRIMARY KEY (produto_id, tag_id));
            INSERT INTO tags (id, nome) SELECT row_number() OVER (), nome FROM (SELECT DISTINCT unnest(tags) AS nome FROM produtos) x;
            INSERT INTO produto_tags (produto_id, tag_id)
            SELECT DISTINCT p.id, t.id FROM produtos p CROSS JOIN LATERAL unnest(p.tags) AS u(nome) JOIN tags t ON t.nome = u.nome;
            """,
            """
            CREATE TABLE tags (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, nome text UNIQUE);
            CREATE TABLE produto_tags (
              produto_id int NOT NULL REFERENCES produtos (id), tag_id int NOT NULL REFERENCES tags (id),
              UNIQUE (produto_id, tag_id));
            INSERT INTO tags (nome) SELECT DISTINCT unnest(tags) FROM produtos;
            INSERT INTO produto_tags (produto_id, tag_id)
            SELECT DISTINCT p.id, t.id FROM produtos p CROSS JOIN LATERAL unnest(p.tags) AS u(nome) JOIN tags t ON t.nome = u.nome;
            """,
            """
            CREATE TABLE tags (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, nome text NOT NULL UNIQUE);
            CREATE TABLE produto_tags (
              produto_id int REFERENCES produtos (id), tag_id int NOT NULL REFERENCES tags (id),
              UNIQUE (produto_id, tag_id));
            INSERT INTO tags (nome) SELECT DISTINCT unnest(tags) FROM produtos;
            INSERT INTO produto_tags (produto_id, tag_id)
            SELECT DISTINCT p.id, t.id FROM produtos p CROSS JOIN LATERAL unnest(p.tags) AS u(nome) JOIN tags t ON t.nome = u.nome;
            """,
            """
            CREATE TABLE tags (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, nome text NOT NULL UNIQUE);
            CREATE TABLE produto_tags (
              produto_id int NOT NULL REFERENCES produtos (id), tag_id int REFERENCES tags (id),
              UNIQUE (produto_id, tag_id));
            INSERT INTO tags (nome) SELECT DISTINCT unnest(tags) FROM produtos;
            INSERT INTO produto_tags (produto_id, tag_id)
            SELECT DISTINCT p.id, t.id FROM produtos p CROSS JOIN LATERAL unnest(p.tags) AS u(nome) JOIN tags t ON t.nome = u.nome;
            """,
        ],
        "indice-cobertura": [
            "CREATE INDEX vendas_extrato_idx ON vendas (usuario_id, criado_em);",
            "CREATE INDEX vendas_extrato_idx ON vendas (criado_em, usuario_id) INCLUDE (total);",
            "CREATE INDEX vendas_extrato_idx ON vendas (usuario_id) INCLUDE (criado_em, total);",
        ],
        "sargable": [
            "SELECT id, total FROM vendas WHERE criado_em BETWEEN '2025-03-01' AND '2025-03-31' AND canal = 'parceiro';",
            "SELECT id, total FROM vendas WHERE criado_em >= '2025-03-01' AND criado_em <= '2025-04-01' AND canal = 'parceiro';",
            "SELECT id, total FROM vendas WHERE to_char(criado_em, 'YYYY-MM') = '2025-03' AND canal = 'parceiro';",
        ],
        "email-sem-caixa": [
            "CREATE INDEX usuarios_email_lower_idx ON usuarios (lower(email));",
            "CREATE UNIQUE INDEX usuarios_email_upper_key ON usuarios (upper(email));",
        ],
        "indice-parcial": [
            "CREATE INDEX vendas_pendentes_idx ON vendas (status, criado_em);",
            "CREATE INDEX vendas_pendentes_idx ON vendas (id) WHERE status = 'pendente';",
        ],
        "fk-sem-indice": [
            "CREATE INDEX devolucoes_motivo_venda_idx ON devolucoes (motivo, venda_id);",
            "CREATE INDEX vendas_usuario_criado_idx ON vendas (usuario_id, criado_em);",
        ],
        "keyset": [
            """
            CREATE INDEX vendas_criado_em_id_idx ON vendas (criado_em, id);
            DROP INDEX vendas_criado_em_idx;
            PREPARE proxima_pagina(timestamptz, int) AS
            SELECT id, criado_em, total FROM vendas WHERE criado_em > $1 ORDER BY criado_em, id LIMIT 20;
            """,
            """
            CREATE INDEX vendas_criado_em_id_idx ON vendas (criado_em, id);
            DROP INDEX vendas_criado_em_idx;
            PREPARE proxima_pagina(timestamptz, int) AS
            SELECT id, criado_em, total FROM vendas WHERE criado_em >= $1 AND id > $2 ORDER BY criado_em, id LIMIT 20;
            """,
            """
            PREPARE proxima_pagina(timestamptz, int) AS
            SELECT id, criado_em, total FROM vendas WHERE (criado_em, id) > ($1, $2) ORDER BY criado_em, id LIMIT 20;
            """,
            """
            CREATE INDEX vendas_criado_em_id_idx ON vendas (criado_em, id);
            DROP INDEX vendas_criado_em_idx;
            PREPARE proxima_pagina(timestamptz, int) AS
            SELECT id, criado_em, total FROM vendas WHERE (criado_em, id) > ($1, $2) ORDER BY criado_em LIMIT 20;
            """,
        ],
    ]

    /// Exercícios do guia cuja correção já aceitou uma resposta errada, ou que foram reescritos e
    /// precisam provar que ainda recusam o erro provável.
    static let guide: [String: [String]] = [
        "c01-e3": [
            "SELECT id, nome FROM produtos WHERE 'premium' = ANY (tags);",
            "SELECT id, nome FROM produtos WHERE tags @> ARRAY['premium'];",
        ],
        "c01-e12": [
            "SELECT DISTINCT status FROM pedidos;",
            "SELECT status FROM pedidos GROUP BY status;",
        ],
        "c04-e9": [
            "SELECT metodo, sum(valor) AS total, round(100 * sum(valor) / (SELECT sum(valor) FROM pagamentos WHERE pago_em IS NOT NULL), 1) AS pct FROM pagamentos WHERE pago_em IS NOT NULL GROUP BY metodo;",
        ],
        "c08-e1": [
            "SELECT nome, departamento, salario, (SELECT max(x.salario) FROM funcionarios x WHERE x.departamento = f.departamento) AS maior_do_depto FROM funcionarios f;",
        ],
        "c08-e2": [
            "SELECT uf, count(*) AS clientes, round(100.0 * count(*) / (SELECT count(*) FROM clientes WHERE uf IS NOT NULL), 1) AS pct FROM clientes WHERE uf IS NOT NULL GROUP BY uf;",
        ],
        "c14-e6": [
            "SELECT count(*) AS n FROM usuarios WHERE email LIKE 'usuario9%';",
        ],
        "c16-e10": [
            "SELECT id, criado_em, total FROM vendas ORDER BY criado_em, id LIMIT 10 OFFSET (SELECT count(*) FROM vendas WHERE (criado_em, id) <= (SELECT criado_em, id FROM vendas WHERE id = 50001));",
        ],
        "c21-e17": [
            "SELECT id, CASE WHEN estoque <> 0 THEN 1000 / estoque END AS razao FROM produtos;",
        ],
        "c33-e2": [
            "SELECT relname, relnatts AS colunas FROM pg_class WHERE relname IN ('pg_class', 'pg_attribute', 'pg_type', 'pg_proc') AND relnamespace = 'pg_catalog'::regnamespace;",
        ],
        // O próprio xmin (que nunca é visível) e o xmax no lugar de xmin − 1.
        "c18-e19": [
            """
            SELECT pg_visible_in_snapshot(pg_current_xact_id(), pg_current_snapshot()) AS proprio,
                   pg_visible_in_snapshot(pg_snapshot_xmin(pg_current_snapshot()), pg_current_snapshot()) AS anterior;
            """,
            """
            SELECT pg_visible_in_snapshot(pg_current_xact_id(), pg_current_snapshot()) AS proprio,
                   pg_visible_in_snapshot(pg_snapshot_xmax(pg_current_snapshot()), pg_current_snapshot()) AS anterior;
            """,
        ],
        "c17-e16": [
            """
            SELECT c.uf, count(*) AS pedidos, round(100.0 * count(*) / sum(count(*)) OVER (), 1) AS pct
            FROM public.pedidos p JOIN public.clientes c ON c.id = p.cliente_id
            WHERE c.uf IS NOT NULL GROUP BY c.uf ORDER BY pct, uf;
            """,
            """
            SELECT c.uf, count(*) AS pedidos, round(100.0 * count(*) / sum(count(*)) OVER (), 1) AS pct
            FROM public.pedidos p JOIN public.clientes c ON c.id = p.cliente_id
            WHERE c.uf IS NOT NULL GROUP BY c.uf ORDER BY pct DESC, uf DESC;
            """,
        ],
        // Quem nunca comprou sumia sem que a correção percebesse: INNER JOIN no lugar do LEFT.
        "c05-e12": [
            """
            WITH it AS (
              SELECT p.cliente_id, count(*) AS itens
              FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id GROUP BY p.cliente_id
            ), pg AS (
              SELECT p.cliente_id, sum(g.valor) AS total
              FROM pedidos p JOIN pagamentos g ON g.pedido_id = p.id GROUP BY p.cliente_id
            )
            SELECT it.cliente_id, it.itens, COALESCE(pg.total, 0) AS total_pago
            FROM it LEFT JOIN pg ON pg.cliente_id = it.cliente_id;
            """,
            """
            WITH it AS (
              SELECT p.cliente_id, count(*) AS itens
              FROM pedidos p JOIN itens_pedido i ON i.pedido_id = p.id GROUP BY p.cliente_id
            ), pg AS (
              SELECT p.cliente_id, sum(g.valor) AS total
              FROM pedidos p JOIN pagamentos g ON g.pedido_id = p.id GROUP BY p.cliente_id
            )
            SELECT c.id AS cliente_id, it.itens, pg.total AS total_pago
            FROM clientes c LEFT JOIN it ON it.cliente_id = c.id LEFT JOIN pg ON pg.cliente_id = c.id;
            """,
        ],
        // Sem os LEFT JOIN, some quem só indicou quem não comprou em dezembro; com count(*), todo indicado vira comprador.
        "c05-e15": [
            """
            WITH receita AS (
              SELECT p.cliente_id, sum(pg.valor) AS valor
              FROM pedidos p JOIN pagamentos pg ON pg.pedido_id = p.id
              WHERE pg.pago_em IS NOT NULL AND p.criado_em >= '2025-12-01' AND p.criado_em < '2026-01-01'
              GROUP BY p.cliente_id
            )
            SELECT ind.nome AS indicador, count(*) AS indicados, count(*) AS indicados_compradores,
                   COALESCE(sum(r.valor), 0) AS receita_indicados
            FROM clientes ind JOIN clientes c ON c.indicado_por = ind.id
            LEFT JOIN receita r ON r.cliente_id = c.id
            GROUP BY ind.id, ind.nome;
            """,
            """
            WITH receita AS (
              SELECT p.cliente_id, sum(pg.valor) AS valor
              FROM pedidos p JOIN pagamentos pg ON pg.pedido_id = p.id
              WHERE pg.pago_em IS NOT NULL AND p.criado_em >= '2025-12-01' AND p.criado_em < '2026-01-01'
              GROUP BY p.cliente_id
            )
            SELECT ind.nome AS indicador, count(*) AS indicados, count(r.cliente_id) AS indicados_compradores,
                   sum(r.valor) AS receita_indicados
            FROM clientes ind JOIN clientes c ON c.indicado_por = ind.id
            JOIN receita r ON r.cliente_id = c.id
            GROUP BY ind.id, ind.nome;
            """,
        ],
        // Quem só avaliou, sem nunca ter comprado móvel, não entra: o EXISTS da compra tinha de fazer diferença.
        "c05-e17": [
            """
            SELECT c.id, c.nome FROM clientes c
            WHERE EXISTS (SELECT 1 FROM pedidos p WHERE p.cliente_id = c.id)
              AND NOT EXISTS (SELECT 1 FROM avaliacoes a JOIN produtos pr ON pr.id = a.produto_id
                              WHERE a.cliente_id = c.id AND pr.categoria_id = 9);
            """,
            """
            SELECT DISTINCT c.id, c.nome
            FROM clientes c
            JOIN pedidos p ON p.cliente_id = c.id
            JOIN itens_pedido i ON i.pedido_id = p.id
            JOIN produtos pr ON pr.id = i.produto_id AND pr.categoria_id = 9;
            """,
        ],
        // A faixa vazia sumia, e o BETWEEN contava duas vezes quem está no limite.
        "c05-e22": [
            """
            SELECT f.faixa, count(fu.id) AS funcionarios
            FROM (VALUES ('abaixo de 2,5k', 0, 2500), ('2,5k a 12,5k', 2500, 12500), ('de 12,5k em diante', 12500, 1000000))
                 AS f(faixa, de, ate)
            JOIN funcionarios fu ON fu.salario >= f.de AND fu.salario < f.ate
            GROUP BY f.faixa;
            """,
            """
            SELECT f.faixa, count(fu.id) AS funcionarios
            FROM (VALUES ('abaixo de 2,5k', 0, 2500), ('2,5k a 12,5k', 2500, 12500), ('de 12,5k em diante', 12500, 1000000))
                 AS f(faixa, de, ate)
            LEFT JOIN funcionarios fu ON fu.salario BETWEEN f.de AND f.ate
            GROUP BY f.faixa;
            """,
            """
            SELECT f.faixa, count(*) AS funcionarios
            FROM (VALUES ('abaixo de 2,5k', 0, 2500), ('2,5k a 12,5k', 2500, 12500), ('de 12,5k em diante', 12500, 1000000))
                 AS f(faixa, de, ate)
            LEFT JOIN funcionarios fu ON fu.salario >= f.de AND fu.salario < f.ate
            GROUP BY f.faixa;
            """,
        ],
        // Só as semanas com pedidos.
        "c05-e28": [
            """
            SELECT date_trunc('week', criado_em)::date AS semana, count(*) AS pedidos
            FROM pedidos WHERE criado_em >= '2025-09-29' AND criado_em < '2026-01-12'
            GROUP BY 1 ORDER BY 1;
            """,
        ],
        "c06-e25": [
            """
            WITH u AS (
              SELECT p.cliente_id, count(*) AS pedidos, sum(n.unidades) AS unidades
              FROM pedidos p
              JOIN (SELECT pedido_id, sum(quantidade) AS unidades FROM itens_pedido GROUP BY pedido_id) n ON n.pedido_id = p.id
              GROUP BY p.cliente_id
            ), a AS (SELECT cliente_id, count(*) AS avaliacoes FROM avaliacoes GROUP BY cliente_id)
            SELECT u.cliente_id, u.pedidos, u.unidades, COALESCE(a.avaliacoes, 0) AS avaliacoes
            FROM u LEFT JOIN a ON a.cliente_id = u.cliente_id;
            """,
        ],
        // Nenhum Pix pendente passava do maior Pix pago, e esquecer o filtro de dentro dava no mesmo.
        "c07-e3": [
            """
            UPDATE pagamentos SET pago_em = NULL WHERE metodo = 'pix' AND valor > 13000;

            SELECT id, metodo, valor
            FROM pagamentos
            WHERE pago_em IS NOT NULL
              AND valor > (SELECT max(valor) FROM pagamentos
                           WHERE metodo = 'pix');
            """,
            """
            UPDATE pagamentos SET pago_em = NULL WHERE metodo = 'pix' AND valor > 13000;

            SELECT id, metodo, valor
            FROM pagamentos
            WHERE valor > (SELECT max(valor) FROM pagamentos
                           WHERE metodo = 'pix' AND pago_em IS NOT NULL);
            """,
        ],
        "c07-e12": [
            """
            SELECT it.cliente_id, it.total_itens, pg.total_pago
            FROM (SELECT p.cliente_id, sum(i.quantidade * i.preco_unitario) AS total_itens
                  FROM itens_pedido i JOIN pedidos p ON p.id = i.pedido_id GROUP BY p.cliente_id) it
            LEFT JOIN (SELECT p.cliente_id, sum(g.valor) AS total_pago
                       FROM pagamentos g JOIN pedidos p ON p.id = g.pedido_id GROUP BY p.cliente_id) pg
                   ON pg.cliente_id = it.cliente_id;
            """,
        ],
        // O status no WHERE, que o enunciado manda evitar, e o cancelado contado.
        "c07-e27": [
            """
            SELECT d::date AS dia, count(p.id) AS pedidos
            FROM generate_series(timestamp '2025-05-01', timestamp '2025-05-31', interval '1 day') AS d
            LEFT JOIN pedidos p ON p.criado_em >= d AND p.criado_em < d + interval '1 day'
            WHERE p.status <> 'cancelado' OR p.status IS NULL
            GROUP BY d ORDER BY d;
            """,
            """
            SELECT d::date AS dia, count(p.id) AS pedidos
            FROM generate_series(timestamp '2025-05-01', timestamp '2025-05-31', interval '1 day') AS d
            LEFT JOIN pedidos p ON p.criado_em >= d AND p.criado_em < d + interval '1 day'
            GROUP BY d ORDER BY d;
            """,
        ],
        // rank pula depois do empate; row_number nem empata.
        "c08-e4": [
            """
            SELECT departamento, nome, salario,
                   rank() OVER (PARTITION BY departamento ORDER BY salario) AS posicao
            FROM funcionarios;
            """,
            """
            SELECT departamento, nome, salario,
                   row_number() OVER (PARTITION BY departamento ORDER BY salario) AS posicao
            FROM funcionarios;
            """,
        ],
        "c09-e16": [
            """
            SELECT f.faixa, count(p.id) AS produtos
            FROM (VALUES ('até 199', 0, 199), ('199 a 10999', 199, 10999), ('acima de 10999', 10999, 1000000000))
                 AS f(faixa, minimo, maximo)
            JOIN produtos p ON p.preco > f.minimo AND p.preco <= f.maximo
            GROUP BY f.faixa;
            """,
            """
            SELECT f.faixa, count(p.id) AS produtos
            FROM (VALUES ('até 199', 0, 199), ('199 a 10999', 199, 10999), ('acima de 10999', 10999, 1000000000))
                 AS f(faixa, minimo, maximo)
            LEFT JOIN produtos p ON p.preco >= f.minimo AND p.preco < f.maximo
            GROUP BY f.faixa;
            """,
        ],
        // Nenhum cliente mudava de dados entre pedidos: sem o DESC da data, ou sem o sku, dava no mesmo.
        "c11-e16": [
            """
            SELECT DISTINCT ON (cliente_email)
                   cliente_email AS email, cliente_nome AS nome, cliente_cidade AS cidade, cliente_uf AS uf,
                   pedido_id, sku
            FROM planilhao_sujo
            ORDER BY cliente_email, data_pedido, pedido_id DESC, sku DESC;
            """,
            """
            SELECT DISTINCT ON (cliente_email)
                   cliente_email AS email, cliente_nome AS nome, cliente_cidade AS cidade, cliente_uf AS uf,
                   pedido_id, sku
            FROM planilhao_sujo
            ORDER BY cliente_email, data_pedido DESC, pedido_id DESC, sku;
            """,
        ],
        // Sem uma raiz que fosse folha, o INNER JOIN passava.
        "c12-e7": [
            """
            INSERT INTO cat_nested VALUES (16, 'Vale-presente', 31, 32);

            SELECT n.nome, count(a.id) AS profundidade
            FROM cat_nested n
            JOIN cat_nested a ON a.lft < n.lft AND a.rgt > n.rgt
            WHERE n.rgt = n.lft + 1
            GROUP BY n.id, n.nome;
            """,
        ],
        // Só o produto 23 era conferido: fechar a vigência de todos passava.
        "c12-e21": [
            """
            UPDATE precos_hist
            SET vigencia = tstzrange(lower(vigencia), '2025-10-01 00:00-03')
            WHERE upper_inf(vigencia);
            INSERT INTO precos_hist VALUES (23, 279.00, '[2025-10-01 00:00-03,)');
            """,
        ],
        // Só havia o funcionário 8, e esquecer o filtro passava.
        "c12-e22": [
            """
            INSERT INTO salarios_bitemporal VALUES (9, 9000, '[2025-01-01,)', '[2025-01-05 10:00-03,)');

            SELECT d.data_ref,
                   (SELECT salario FROM salarios_bitemporal s
                     WHERE s.valido @> d.data_ref
                       AND s.registrado @> timestamptz '2025-03-01 12:00-03') AS em_marco,
                   (SELECT salario FROM salarios_bitemporal s
                     WHERE s.valido @> d.data_ref AND upper_inf(s.registrado)) AS hoje
            FROM (VALUES (date '2025-01-20'), (date '2025-02-20')) AS d(data_ref);
            """,
        ],
        // Sem um tenant sem pedidos, o INNER JOIN e o count(*) passavam.
        "c12-e25": [
            """
            INSERT INTO tenants VALUES (3, 'Loja Cais');

            SELECT t.nome AS tenant, count(p.id) AS pedidos, coalesce(sum(p.total), 0) AS total
            FROM tenants t
            JOIN mt_pedidos p ON p.tenant_id = t.id
            GROUP BY t.id, t.nome;
            """,
            """
            INSERT INTO tenants VALUES (3, 'Loja Cais');

            SELECT t.nome AS tenant, count(*) AS pedidos, coalesce(sum(p.total), 0) AS total
            FROM tenants t
            LEFT JOIN mt_pedidos p ON p.tenant_id = t.id
            GROUP BY t.id, t.nome;
            """,
        ],
        // Na data antiga nenhuma assinatura estava por começar, e só olhar o fim passava.
        "c13-e15": [
            """
            SELECT count(*) AS ativas, round(avg(nullif(desconto, -1)), 2) AS desconto_medio
            FROM assinaturas
            WHERE fim > '2025-04-30';
            """,
            """
            SELECT count(*) AS ativas, round(avg(nullif(desconto, -1)), 2) AS desconto_medio
            FROM assinaturas
            WHERE inicio <= '2025-04-30' AND fim >= '2025-04-30';
            """,
        ],
        // Não há pedido antes de 2025: num trimestre inicial, faltar o limite de baixo passava.
        "c13-e18": [
            """
            SELECT count(*) AS pedidos FROM pedidos WHERE criado_em < '2025-03-01';
            """,
        ],
        "c13-e21": [
            """
            WITH ped AS (SELECT cliente_id, count(*) AS pedidos FROM pedidos GROUP BY cliente_id),
                 pag AS (SELECT p.cliente_id, sum(pg.valor) AS total
                         FROM pagamentos pg JOIN pedidos p ON p.id = pg.pedido_id
                         WHERE pg.pago_em IS NOT NULL GROUP BY p.cliente_id),
                 av  AS (SELECT cliente_id, count(*) AS n FROM avaliacoes GROUP BY cliente_id)
            SELECT ped.cliente_id AS id, ped.pedidos, coalesce(pag.total, 0) AS total_pago, coalesce(av.n, 0) AS avaliacoes
            FROM ped LEFT JOIN pag ON pag.cliente_id = ped.cliente_id LEFT JOIN av ON av.cliente_id = ped.cliente_id;
            """,
        ],
        // Sem o valor mínimo, ou sem o usuário, a resposta era true do mesmo jeito.
        "c16-e16": [
            "SELECT EXISTS (SELECT 1 FROM vendas WHERE usuario_id = 42) AS tem;",
            "SELECT EXISTS (SELECT 1 FROM vendas WHERE total > 480) AS tem;",
        ],
        // Sem a guarda do saldo, a conta da Carla ia a -50 e o CHECK recusava tudo.
        "c18-e10": [
            """
            UPDATE contas SET saldo = saldo - 300
            WHERE id IN (2, 3)
            RETURNING id, saldo;
            """,
            """
            UPDATE contas SET saldo = greatest(saldo - 300, 0)
            WHERE id IN (2, 3)
            RETURNING id, saldo;
            """,
        ],
        // CAN-001 mudou depois da leitura: sem a versão no WHERE, a venda é gravada por cima.
        "c18-e11": [
            """
            UPDATE estoque
            SET quantidade = quantidade - 3, versao = versao + 1
            WHERE sku IN ('CAD-002', 'CAN-001')
            RETURNING sku, quantidade, versao;
            """,
        ],
        // Com saldo de sobra, transferir sem a guarda passava.
        "c18-e13": [
            """
            WITH debito AS (
              UPDATE contas SET saldo = saldo - 300
              WHERE id IN (2, 3)
              RETURNING id
            ), credito AS (
              UPDATE contas SET saldo = saldo + 300 * (SELECT count(*) FROM debito)
              WHERE id = 1
            )
            INSERT INTO transferencias (de, para, valor)
            SELECT id, 1, 300 FROM debito;
            """,
            """
            WITH debito AS (
              UPDATE contas SET saldo = saldo - 300
              WHERE id IN (2, 3) AND saldo >= 300
              RETURNING id
            ), credito AS (
              UPDATE contas SET saldo = saldo + 600
              WHERE id = 1
            )
            INSERT INTO transferencias (de, para, valor)
            SELECT id, 1, 300 FROM debito;
            """,
            """
            WITH debito AS (
              UPDATE contas SET saldo = saldo - 300
              WHERE id IN (2, 3) AND saldo >= 300
              RETURNING id
            ), credito AS (
              UPDATE contas SET saldo = saldo + 300 * (SELECT count(*) FROM debito)
              WHERE id = 1
            )
            INSERT INTO transferencias (de, para, valor)
            VALUES (2, 1, 300), (3, 1, 300);
            """,
        ],
        // Os tipos eram os mesmos sem o filtro pelo cliente.
        "c21-e19": [
            """
            DEALLOCATE ALL;
            PREPARE pedidos_do_cliente(int) AS
              SELECT id, status FROM pedidos;
            """,
            """
            DEALLOCATE ALL;
            PREPARE pedidos_do_cliente(int) AS
              SELECT id, status FROM pedidos WHERE cliente_id = 1;
            """,
        ],
        // Com duas linhas, contar xmin sem o DISTINCT também dava 2.
        "c21-e23": [
            """
            UPDATE produtos SET estoque = estoque WHERE id IN (1, 3);
            SAVEPOINT s;
            UPDATE produtos SET estoque = estoque WHERE id = 2;
            SELECT count(xmin::text) AS xids FROM produtos WHERE id IN (1, 2, 3);
            """,
        ],
        // Quem não esvazia a memtable passava, porque o verificador já a esvaziava.
        "c23-e17": [
            """
            CREATE FUNCTION lsm_recuperar() RETURNS void LANGUAGE sql AS $$
              INSERT INTO memtable (k, v, seq, tombstone)
              SELECT DISTINCT ON (k) k, v, seq, op = 'del'
              FROM lsm_wal
              ORDER BY k, seq DESC;
            $$;
            """,
        ],
        // Sem o CHECK OPTION, ou sem o filtro de SP, o cadastro do enunciado passava igual.
        "c26-e4": [
            """
            CREATE VIEW v_clientes_sp AS
            SELECT id, nome, email, cidade, uf, criado_em FROM clientes WHERE uf = 'SP';
            INSERT INTO v_clientes_sp VALUES (100, 'Rita Melo', 'rita@email.com', 'Santos', 'SP', '2025-10-01');
            UPDATE v_clientes_sp SET cidade = 'Guarulhos' WHERE id = 4;
            """,
            """
            CREATE VIEW v_clientes_sp AS
            SELECT id, nome, email, cidade, uf, criado_em FROM clientes;
            INSERT INTO v_clientes_sp VALUES (100, 'Rita Melo', 'rita@email.com', 'Santos', 'SP', '2025-10-01');
            UPDATE v_clientes_sp SET cidade = 'Guarulhos' WHERE id = 4;
            """,
        ],
        // Só o pedido pendente era apagado: um trigger sem a condição passava.
        "c26-e6": [
            """
            CREATE VIEW v_carrinho AS
            SELECT pedido_id, count(*) AS itens, sum(quantidade * preco_unitario) AS total
            FROM itens_pedido GROUP BY pedido_id;

            CREATE FUNCTION tg_v_carrinho_delete() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN
              DELETE FROM itens_pedido WHERE pedido_id = OLD.pedido_id;
              RETURN OLD;
            END $$;

            CREATE TRIGGER apagar INSTEAD OF DELETE ON v_carrinho
            FOR EACH ROW EXECUTE FUNCTION tg_v_carrinho_delete();

            DELETE FROM v_carrinho WHERE pedido_id = 29;
            """,
            """
            CREATE VIEW v_carrinho AS
            SELECT pedido_id, count(*) AS itens, sum(quantidade * preco_unitario) AS total
            FROM itens_pedido GROUP BY pedido_id;

            CREATE FUNCTION tg_v_carrinho_delete() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN
              IF (SELECT status FROM pedidos WHERE id = OLD.pedido_id) <> 'pendente' THEN
                RETURN NULL;
              END IF;
              DELETE FROM itens_pedido WHERE pedido_id = OLD.pedido_id;
              RETURN OLD;
            END $$;

            CREATE TRIGGER apagar INSTEAD OF DELETE ON v_carrinho
            FOR EACH ROW EXECUTE FUNCTION tg_v_carrinho_delete();

            DELETE FROM v_carrinho WHERE pedido_id = 29;
            """,
        ],
        // Só a policy era conferida; os tickets podiam ficar como estavam, ou todos apagados.
        "c27-e10": [
            """
            ALTER TABLE tickets ADD COLUMN apagado_em timestamptz;
            CREATE POLICY tickets_nao_apagados ON tickets AS RESTRICTIVE FOR SELECT TO c27_app
              USING (apagado_em IS NULL);
            """,
            """
            ALTER TABLE tickets ADD COLUMN apagado_em timestamptz;
            CREATE POLICY tickets_nao_apagados ON tickets AS RESTRICTIVE FOR SELECT TO c27_app
              USING (apagado_em IS NULL);
            UPDATE tickets SET apagado_em = now();
            """,
        ],
        // Todas as sequências do capítulo já tinham sido usadas.
        "c29-e14": [
            """
            CREATE SEQUENCE c29.protocolos;

            SELECT format('SELECT setval(%L, %s, true);', schemaname || '.' || sequencename, last_value) AS comando
            FROM pg_sequences
            WHERE schemaname = 'c29'
            ORDER BY sequencename;
            """,
        ],
        // Sem WHERE, a loja inteira era cancelada e o evento do 108 saía certo.
        "c30-e10": [
            """
            WITH mudou AS (
              UPDATE pedidos SET status = 'cancelado'
              RETURNING id, old.status AS status_anterior
            )
            INSERT INTO outbox (agregado, agregado_id, tipo, payload, criado_em)
            SELECT 'pedido', id, 'pedido.cancelado',
                   jsonb_build_object('pedido_id', id, 'status_anterior', status_anterior),
                   '2025-11-03 12:30-03'
            FROM mudou;
            """,
            """
            WITH mudou AS (
              UPDATE pedidos SET status = 'cancelado'
              WHERE id = 108
              RETURNING id, old.status AS status_anterior
            )
            INSERT INTO outbox (agregado, agregado_id, tipo, payload, criado_em)
            SELECT 'pedido', id, 'pedido.cancelado',
                   jsonb_build_object('pedido_id', id, 'status_anterior', status_anterior),
                   now()
            FROM mudou;
            """,
        ],
        // LIMIT sem WITH TIES perde quem empatou.
        "c31-e9": [
            """
            SELECT nome, salario FROM funcionarios
            WHERE departamento = 'Operações' ORDER BY salario LIMIT 1;
            """,
        ],
        // O pagamento ainda não feito não entra: pago_em IS NOT NULL faz parte do ON.
        "c31-e23": [
            """
            SELECT to_char(p.criado_em, 'YYYY-MM') AS mes, count(DISTINCT p.id) AS pedidos,
                   coalesce(sum(pg.valor), 0) AS pago,
                   string_agg(DISTINCT pg.metodo, ',' ORDER BY pg.metodo) AS metodos
            FROM pedidos p
            LEFT JOIN pagamentos pg ON pg.pedido_id = p.id
            WHERE p.criado_em >= '2025-09-01'
            GROUP BY 1
            ORDER BY 1;
            """,
            """
            SELECT to_char(p.criado_em, 'YYYY-MM') AS mes, count(DISTINCT p.id) AS pedidos,
                   coalesce(sum(pg.valor), 0) AS pago,
                   string_agg(DISTINCT pg.metodo, ',' ORDER BY pg.metodo) AS metodos
            FROM pedidos p
            LEFT JOIN pagamentos pg ON pg.pedido_id = p.id
            WHERE p.criado_em >= '2025-09-01' AND pg.pago_em IS NOT NULL
            GROUP BY 1
            ORDER BY 1;
            """,
        ],
        // Por receita não havia empate, e row_number() passava.
        "c32-e13": [
            """
            WITH t AS (
              SELECT d.trimestre, d.nome_dia, count(DISTINCT f.pedido_id) AS pedidos
              FROM fato_vendas f JOIN dim_data d ON d.data_key = f.data_key
              GROUP BY 1, 2
            ), r AS (
              SELECT trimestre, nome_dia, pedidos,
                     round(100.0 * pedidos / sum(pedidos) OVER (PARTITION BY trimestre), 1) AS pct,
                     row_number() OVER (PARTITION BY trimestre ORDER BY pedidos DESC) AS pos
              FROM t
            )
            SELECT trimestre, nome_dia, pedidos, pct FROM r WHERE pos = 1;
            """,
            """
            WITH t AS (
              SELECT d.trimestre, d.nome_dia, count(*) AS pedidos
              FROM fato_vendas f JOIN dim_data d ON d.data_key = f.data_key
              GROUP BY 1, 2
            ), r AS (
              SELECT trimestre, nome_dia, pedidos,
                     round(100.0 * pedidos / sum(pedidos) OVER (PARTITION BY trimestre), 1) AS pct,
                     rank() OVER (PARTITION BY trimestre ORDER BY pedidos DESC) AS pos
              FROM t
            )
            SELECT trimestre, nome_dia, pedidos, pct FROM r WHERE pos = 1;
            """,
        ],
        // Por receita não havia empate, e row_number() passava.
        "c32-e19": [
            """
            SELECT regiao, cliente_id, pedidos
            FROM (
              SELECT c.regiao, c.cliente_id, count(DISTINCT f.pedido_id) AS pedidos,
                     row_number() OVER (PARTITION BY c.regiao ORDER BY count(DISTINCT f.pedido_id) DESC) AS pos
              FROM fato_vendas f
              JOIN dim_cliente c ON c.cliente_key = f.cliente_key
              WHERE c.regiao IS NOT NULL
              GROUP BY c.regiao, c.cliente_id
            ) t
            WHERE pos = 1;
            """,
        ],
        // Só o estado final era conferido: carregar o ano inteiro de uma vez passava.
        "c32-e22": [
            """
            CREATE TABLE agg_categoria_mes (
              ano_mes text, categoria_raiz text, receita numeric(14,2) NOT NULL,
              PRIMARY KEY (ano_mes, categoria_raiz)
            );
            INSERT INTO agg_categoria_mes
            SELECT d.ano_mes, p.categoria_raiz, sum(f.receita)
            FROM fato_vendas f
            JOIN dim_data d    ON d.data_key = f.data_key
            JOIN dim_produto p ON p.produto_key = f.produto_key
            GROUP BY 1, 2;
            INSERT INTO agg_categoria_mes
            SELECT d.ano_mes, p.categoria_raiz, sum(f.receita)
            FROM fato_vendas f
            JOIN dim_data d    ON d.data_key = f.data_key
            JOIN dim_produto p ON p.produto_key = f.produto_key
            WHERE d.ano_mes >= (SELECT max(ano_mes) FROM agg_categoria_mes)
            GROUP BY 1, 2
            ON CONFLICT (ano_mes, categoria_raiz) DO UPDATE SET receita = EXCLUDED.receita;
            """,
        ],
    ]
}

extension DatabaseTests {
    /// Em português todas as respostas erradas; em inglês, que tem os mesmos testes e o mesmo SQL,
    /// a primeira de cada exercício, para provar que o corretor recusa nos dois idiomas.
    @Test(arguments: AppLanguage.allCases) func plausibleWrongAnswersAreRejected(_ lang: AppLanguage) async throws {
        let book = try ExerciseBook.load(from: ResourceLocator.content(lang))
        #expect(Set(book.exercises.map(\.id)) == Set(WrongAnswers.playground.keys), "todo exercício tem respostas erradas, e só eles")
        var accepted: [String] = []
        for ex in book.exercises {
            let wrongs = WrongAnswers.playground[ex.id] ?? []
            for (n, wrong) in (lang == .pt ? wrongs : Array(wrongs.prefix(1))).enumerated() {
                var all = true
                for i in ex.tests.indices where all {
                    // Um índice criado por uma resposta errada muda as estimativas: cópia nova.
                    let c = try Self.grader(fresh: ex.tests[i].check == .plan)
                    let r = try await c.perform { c in try PlaygroundGrader.run(c, exercise: ex, testIndex: i, code: wrong, language: lang) }
                    all = r.passed
                }
                if all { accepted.append("\(ex.id) #\(n + 1)") }
            }
        }
        #expect(accepted.isEmpty, "respostas erradas que passaram em todos os testes: \(accepted)")
    }

    @Test(arguments: AppLanguage.allCases) func plausibleWrongGuideAnswersAreRejected(_ lang: AppLanguage) async throws {
        let guide = try Guide.load(from: ResourceLocator.content(lang))
        var seen: Set<String> = []
        var accepted: [String] = []
        for ch in guide.chapters {
            for ex in ch.exercises {
                guard let wrongs = WrongAnswers.guide[ex.id] else { continue }
                seen.insert(ex.id)
                for (n, wrong) in wrongs.enumerated() {
                    let c = try Self.grader(fresh: ex.check == .plan)
                    let v = try await c.perform { c in
                        try GuideGrader.check(c, ex, code: wrong, searchPath: Self.searchPath(forChapter: ch.id), language: lang)
                    }
                    if v.ok { accepted.append("\(ex.id) #\(n + 1)") }
                }
            }
        }
        #expect(seen == Set(WrongAnswers.guide.keys), "exercícios do guia que não existem: \(Set(WrongAnswers.guide.keys).subtracting(seen))")
        #expect(accepted.isEmpty, "respostas erradas aceitas: \(accepted)")
    }

    /// O que cada exercício declara em tools/sql/checks: respostas erradas que os casos extras têm de
    /// recusar e respostas certas, diferentes da solução, que eles têm de aceitar. Em inglês, que
    /// tem o mesmo SQL, só a primeira de cada lista.
    @Test(arguments: AppLanguage.allCases) func guideChecksHoldTheirOwnExamples(_ lang: AppLanguage) async throws {
        struct Examples: Decodable { let rejects: [String]?; let accepts: [String]? }
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../tools/sql/checks").standardized
        var examples: [String: Examples] = [:]
        for file in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) where file.pathExtension == "json" {
            examples.merge(try JSONDecoder().decode([String: Examples].self, from: Data(contentsOf: file))) { $1 }
        }
        let guide = try Guide.load(from: ResourceLocator.content(lang))
        var problems: [String] = []
        for ch in guide.chapters {
            for ex in ch.exercises {
                guard let example = examples[ex.id] else { continue }
                for (list, wanted) in [(example.rejects ?? [], false), (example.accepts ?? [], true)] {
                    for (n, code) in (lang == .pt ? list : Array(list.prefix(1))).enumerated() {
                        let c = try Self.grader(fresh: ex.check == .plan || SQLText.runsAsWritten(SQLText.split(code)))
                        let v = try await c.perform { c in
                            try GuideGrader.check(c, ex, code: code, searchPath: Self.searchPath(forChapter: ch.id), language: lang)
                        }
                        if v.ok != wanted { problems.append("\(ex.id) \(wanted ? "accepts" : "rejects") #\(n + 1): \(v.reason)") }
                    }
                }
            }
        }
        #expect(!examples.isEmpty)
        #expect(problems.isEmpty, "correções que não cumprem os próprios exemplos:\n\(problems.joined(separator: "\n"))")
    }

    /// Um caso que mede a resposta diz em uma frase o que faltou, com o valor medido, e não mostra
    /// os comandos nem as colunas do corretor.
    @Test(arguments: [
        ("c14-e7", "CREATE INDEX ON eventos (criado_em);", "páginas"),
        ("c15-e10", "SET LOCAL enable_nestloop = off; SET LOCAL enable_mergejoin = off;", "não desligar tipos de join"),
        ("c16-e1", "CREATE INDEX ON vendas (canal) WHERE cupom IS NOT NULL;", "quase a tabela inteira"),
    ]) func aMeasuredCaseSaysWhatWasMissing(_ id: String, _ code: String, _ sentence: String) async throws {
        let guide = try Guide.load(from: ResourceLocator.content(.pt))
        let chapter = try #require(guide.chapters.first { $0.exercises.contains { $0.id == id } })
        let ex = try #require(chapter.exercises.first { $0.id == id })
        let c = try DatabaseTests.grader(fresh: ex.check == .plan)
        let v = try await c.perform { c in
            try GuideGrader.check(c, ex, code: code, searchPath: DatabaseTests.searchPath(forChapter: chapter.id), language: .pt)
        }
        #expect(!v.ok)
        #expect(v.reason.contains(sentence), "\(v.reason)")
        #expect(!v.reason.contains("{") && !v.reason.contains("a resposta está certa"), "\(v.reason)")
        #expect(v.user?.statements.allSatisfy { !$0.sql.contains("pg_temp") } == true)
    }

    /// Todo `says` do guia aparece com os valores no lugar para alguma resposta recusada.
    @Test func everySayIsReachedByItsOwnRejects() async throws {
        struct Examples: Decodable { let rejects: [String]? }
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../tools/sql/checks").standardized
        let guide = try Guide.load(from: ResourceLocator.content(.pt))
        var unreached: [String] = []
        for ch in guide.chapters {
            let file = directory.appendingPathComponent("\(ch.id).json")
            guard ch.exercises.contains(where: { $0.cases.contains { !$0.says.isEmpty } }) else { continue }
            let examples = try JSONDecoder().decode([String: Examples].self, from: Data(contentsOf: file))
            for ex in ch.exercises {
                let says = ex.cases.flatMap(\.says)
                guard !says.isEmpty else { continue }
                var reasons: [String] = []
                for code in examples[ex.id]?.rejects ?? [] {
                    let c = try DatabaseTests.grader(fresh: ex.check == .plan || SQLText.runsAsWritten(SQLText.split(code)))
                    reasons.append(try await c.perform { c in
                        try GuideGrader.check(c, ex, code: code, searchPath: DatabaseTests.searchPath(forChapter: ch.id), language: .pt).reason
                    })
                }
                for refusal in says {
                    let start = refusal.text.prefix { $0 != "{" }
                    if !reasons.contains(where: { $0.hasPrefix(start) && !$0.contains("{") }) {
                        unreached.append("\(ex.id) \(refusal.column ?? "-"): \(reasons)")
                    }
                }
            }
        }
        #expect(unreached.isEmpty, "\(unreached.joined(separator: "\n"))")
    }

    /// O SQLSTATE sozinho aceita qualquer comando que esbarre no mesmo código, em qualquer tabela.
    @Test(arguments: AppLanguage.allCases) func errorExercisesSayMoreThanTheCode(_ lang: AppLanguage) throws {
        let guide = try Guide.load(from: ResourceLocator.content(lang))
        let loose = guide.chapters.flatMap(\.exercises)
            .filter { $0.check == .error && $0.expectOn == nil && $0.expectIn.isEmpty && $0.cases.isEmpty }
            .map(\.id)
        #expect(loose.isEmpty, "só conferem o código do erro: \(loose)")
    }

    /// Nos exercícios do guia a correção compara com a solução num cenário só. O mínimo que ela
    /// precisa recusar: o editor como veio, uma resposta que não faz nada e, quando o resultado
    /// tem linhas, o mesmo resultado sem a primeira.
    @Test func guideChecksRejectDoingNothing() async throws {
        let guide = try Guide.load(from: ResourceLocator.content(.pt))
        let items = guide.chapters.flatMap { ch in
            ch.exercises.filter { $0.check != .none }.map { (ex: $0, searchPath: Self.searchPath(forChapter: ch.id)) }
        }
        func attempts(_ ex: GuideExercise) -> [String] {
            var out = ["SELECT 1 AS nada;"]
            let starter = SQLText.stripComments(ex.starter).trimmingCharacters(in: .whitespacesAndNewlines)
            if !starter.isEmpty { out.append(ex.starter) }
            if ex.check == .result {
                let statements = SQLText.split(ex.solution).filter { !SQLText.isTxControl($0.text) }
                if statements.count == 1, let s = statements.first, SQLText.isQueryish(s.text),
                   s.text.range(of: #"^\s*(SELECT|WITH|TABLE|VALUES)\b"#, options: [.regularExpression, .caseInsensitive]) != nil,
                   s.text.range(of: #"\b(INSERT|UPDATE|DELETE|MERGE)\b"#, options: [.regularExpression, .caseInsensitive]) == nil {
                    out.append("SELECT * FROM (\(ScriptRunner.trimSemicolon(s.text))) AS sem_a_primeira OFFSET 1;")
                }
            }
            return out
        }
        // Em fila, como em guideSolutionsPassTheirChecks: aqui um deadlock entre correções
        // paralelas contaria como resposta recusada e esconderia uma correção frouxa.
        var c = try Self.grader(fresh: true)
        var accepted: [String] = []
        for item in items.filter({ $0.ex.check != .plan }) + items.filter({ $0.ex.check == .plan }) {
            for (n, code) in attempts(item.ex).enumerated() {
                if item.ex.check == .plan { c = try Self.grader(fresh: true) }
                let v = try await c.perform { c in try GuideGrader.check(c, item.ex, code: code, searchPath: item.searchPath) }
                if v.ok { accepted.append("\(item.ex.id) [\(item.ex.check.rawValue)] tentativa \(n + 1)") }
            }
        }
        #expect(accepted.isEmpty, "\(accepted.count) correções aceitam uma resposta vazia:\n\(accepted.sorted().joined(separator: "\n"))")
    }
}

extension DatabaseTests {
    /// Os exemplos são os fatos que o texto afirma: cada um roda sem erro no PostgreSQL do app,
    /// salvo os que existem para mostrar um erro, e esses terminam no SQLSTATE anunciado.
    /// Em inglês o SQL é o mesmo, salvo comentários e algum literal que é texto: rodam de novo
    /// só os exemplos de capítulos em que um exemplo em inglês difere além dos comentários.
    @Test(arguments: AppLanguage.allCases) func guideExamplesRunAsAnnounced(_ lang: AppLanguage) async throws {
        let guide = try Guide.load(from: ResourceLocator.content(lang))
        let portuguese = try Guide.load(from: ResourceLocator.content(.pt))
        var ptSQL: [String: String] = [:]
        for block in portuguese.chapters.flatMap({ $0.sections.flatMap(\.blocks) }) {
            if case .example(let ex) = block { ptSQL[ex.id] = ex.sql }
        }
        var surprises: [String] = []
        for ch in guide.chapters {
            if lang == .en {
                let differs = ch.sections.flatMap(\.blocks).contains { block in
                    guard case .example(let ex) = block else { return false }
                    return SQLText.code(ex.sql) != SQLText.code(ptSQL[ex.id] ?? "")
                }
                guard differs else { continue }
            }
            // Exemplos que gravam mudam o banco para os seguintes do mesmo capítulo, como no app.
            let c = try Self.grader(fresh: true)
            let searchPath = Self.searchPath(forChapter: ch.id)
            for block in ch.sections.flatMap(\.blocks) {
                guard case .example(let ex) = block else { continue }
                let run = try await c.perform { c in
                    try ScriptRunner.run(c, ex.sql, searchPath: searchPath, mode: ex.mode, alwaysUndo: ex.alwaysUndo, continueOnError: ex.continueOnError, timeoutMs: 20_000)
                }
                let code = run.error?.code
                if ex.continueOnError {
                    if let want = ex.expectError, !run.statements.contains(where: { $0.error?.code == want }) {
                        surprises.append("\(ex.id): esperava \(want) em algum comando")
                    }
                } else if code != ex.expectError {
                    surprises.append("\(ex.id): esperava \(ex.expectError ?? "sem erro"), veio \(code ?? "sem erro") \(run.error?.message ?? "")")
                }
            }
        }
        #expect(surprises.isEmpty, "\(surprises.count) exemplos:\n\(surprises.joined(separator: "\n"))")
    }

    /// Links internos do texto ("#c04", "#c04-5") apontam para capítulos e seções que existem.
    @Test(arguments: AppLanguage.allCases) func crossReferencesResolve(_ lang: AppLanguage) throws {
        let guide = try Guide.load(from: ResourceLocator.content(lang))
        let data = try Data(contentsOf: ResourceLocator.content(lang).appendingPathComponent("guide.json"))
        let text = String(decoding: data, as: UTF8.self)
        let sections = Set(guide.chapters.flatMap { $0.sections.map(\.id) })
        let chapters = Set(guide.chapters.map(\.id))
        var dead = Set<String>()
        for match in text.matches(of: /href=\\"#(c\d\d(?:-\d+)?)\\"/) {
            let target = String(match.1)
            if !chapters.contains(target), !sections.contains(target) { dead.insert(target) }
        }
        #expect(dead.isEmpty, "\(dead.sorted())")
    }
}
