import Foundation
import Testing
@testable import SQLCore
import LearnCore

/// Wrong but plausible answers, one or more per playground exercise: the mistake the exercise
/// exists to teach and the most common slip next to it. Each one has to be rejected by at least one
/// test; if any passes, the exercise's tests are loose.
enum WrongAnswers {
    static let playground: [String: [String]] = [
        "estoque-baixo": [
            "SELECT name, stock, price FROM products WHERE active AND stock <= 20 ORDER BY stock, name;",
            "SELECT name, stock, price FROM products WHERE stock < 20 ORDER BY stock, name;",
            "SELECT name, stock, price FROM products WHERE active AND stock < 20 ORDER BY stock, name DESC;",
        ],
        "cupom-null": [
            "SELECT id, coupon FROM orders WHERE status = 'pendente' AND coupon <> 'BEMVINDO10' ORDER BY id;",
            "SELECT id, coupon FROM orders WHERE status = 'pendente' AND coupon IS NULL ORDER BY id;",
        ],
        "itens-dezembro": [
            """
            SELECT p.id AS order_id, c.name AS customer, pr.name AS product, i.quantity
            FROM orders p JOIN customers c ON c.id = p.customer_id
            JOIN order_items i ON i.order_id = p.id JOIN products pr ON pr.id = i.product_id
            WHERE p.created_at BETWEEN '2025-12-01' AND '2025-12-31'
            ORDER BY order_id, product;
            """,
            """
            SELECT p.id AS order_id, c.name AS customer, pr.name AS product, i.quantity
            FROM orders p JOIN customers c ON c.id = p.customer_id
            JOIN order_items i ON i.order_id = p.id JOIN products pr ON pr.id = i.product_id
            WHERE p.created_at >= '2025-12-01' AND p.created_at <= '2026-01-01'
            ORDER BY order_id, product;
            """,
            """
            SELECT p.id AS order_id, c.name AS customer, pr.name AS product, i.quantity
            FROM orders p JOIN customers c ON c.id = p.customer_id
            JOIN order_items i ON i.order_id = p.id JOIN products pr ON pr.id = i.product_id
            WHERE extract(month FROM p.created_at AT TIME ZONE 'UTC') = 12
              AND extract(year FROM p.created_at AT TIME ZONE 'UTC') = 2025
            ORDER BY order_id, product;
            """,
        ],
        "faturamento-categoria": [
            """
            SELECT c.name AS category, sum(i.quantity * i.unit_price) AS revenue
            FROM order_items i JOIN orders p ON p.id = i.order_id
            JOIN products pr ON pr.id = i.product_id JOIN categories c ON c.id = pr.category_id
            WHERE p.status = 'entregue'
            GROUP BY c.name HAVING sum(i.quantity * i.unit_price) >= 20000
            ORDER BY revenue DESC;
            """,
            """
            SELECT c.name AS category, sum(i.quantity * i.unit_price) AS revenue
            FROM order_items i JOIN orders p ON p.id = i.order_id
            JOIN products pr ON pr.id = i.product_id JOIN categories c ON c.id = pr.category_id
            WHERE p.status <> 'cancelado'
            GROUP BY c.name HAVING sum(i.quantity * i.unit_price) > 20000
            ORDER BY revenue DESC;
            """,
            """
            SELECT c.name AS category, sum(i.quantity * pr.price) AS revenue
            FROM order_items i JOIN orders p ON p.id = i.order_id
            JOIN products pr ON pr.id = i.product_id JOIN categories c ON c.id = pr.category_id
            WHERE p.status = 'entregue'
            GROUP BY c.name HAVING sum(i.quantity * pr.price) > 20000
            ORDER BY revenue DESC;
            """,
        ],
        "painel-mensal": [
            """
            SELECT date_trunc('month', created_at)::date AS month, count(*) AS orders,
                   count(status = 'entregue') AS delivered, count(status = 'cancelado') AS canceled,
                   round(100.0 * count(status = 'cancelado') / count(*), 1) AS cancellation_rate
            FROM orders WHERE created_at >= '2025-01-01' AND created_at < '2026-01-01'
            GROUP BY 1 ORDER BY 1;
            """,
            """
            SELECT date_trunc('month', created_at)::date AS month, count(*) AS orders,
                   count(*) FILTER (WHERE status = 'entregue') AS delivered,
                   count(*) FILTER (WHERE status = 'cancelado') AS canceled,
                   round(100 * count(*) FILTER (WHERE status = 'cancelado') / count(*), 1) AS cancellation_rate
            FROM orders WHERE created_at >= '2025-01-01' AND created_at < '2026-01-01'
            GROUP BY 1 ORDER BY 1;
            """,
            """
            SELECT date_trunc('month', created_at)::date AS month, count(*) AS orders,
                   count(*) FILTER (WHERE status = 'entregue') AS delivered,
                   count(*) FILTER (WHERE status = 'cancelado') AS canceled,
                   round(100.0 * count(*) FILTER (WHERE status = 'cancelado') / count(*), 1) AS cancellation_rate
            FROM orders
            GROUP BY 1 ORDER BY 1;
            """,
            """
            SELECT date_trunc('month', created_at)::date AS month, count(*) AS orders,
                   count(*) FILTER (WHERE status = 'entregue') AS delivered,
                   count(*) FILTER (WHERE status = 'cancelado') AS canceled,
                   round(100.0 * count(*) FILTER (WHERE status = 'cancelado') / count(*), 1) AS cancellation_rate
            FROM orders WHERE created_at BETWEEN '2025-01-01' AND '2025-12-31'
            GROUP BY 1 ORDER BY 1;
            """,
            """
            SELECT date_trunc('month', created_at)::date AS month, count(*) AS orders,
                   count(*) FILTER (WHERE status = 'entregue') AS delivered,
                   count(*) FILTER (WHERE status = 'cancelado') AS canceled,
                   round(100.0 * count(*) FILTER (WHERE status = 'cancelado') / count(*), 1) AS cancellation_rate
            FROM orders WHERE created_at BETWEEN '2025-01-01' AND '2025-12-31 23:59:59'
            GROUP BY 1 ORDER BY 1;
            """,
        ],
        "pedidos-por-cliente": [
            """
            SELECT c.id AS customer_id, c.name, count(*) AS orders
            FROM customers c LEFT JOIN orders p ON p.customer_id = c.id AND p.status <> 'cancelado'
            GROUP BY c.id, c.name;
            """,
            """
            SELECT c.id AS customer_id, c.name, count(p.id) AS orders
            FROM customers c LEFT JOIN orders p ON p.customer_id = c.id
            WHERE p.status <> 'cancelado'
            GROUP BY c.id, c.name;
            """,
        ],
        "contagem-dupla": [
            """
            SELECT p.id AS order_id, sum(i.quantity) AS items, coalesce(sum(pg.value), 0) AS paid
            FROM orders p JOIN order_items i ON i.order_id = p.id
            LEFT JOIN payments pg ON pg.order_id = p.id
            WHERE p.status = 'entregue' GROUP BY p.id;
            """,
            """
            SELECT p.id AS order_id, i.items, pg.paid
            FROM orders p
            JOIN (SELECT order_id, sum(quantity) AS items FROM order_items GROUP BY order_id) i ON i.order_id = p.id
            JOIN (SELECT order_id, sum(value) AS paid FROM payments GROUP BY order_id) pg ON pg.order_id = p.id
            WHERE p.status = 'entregue';
            """,
        ],
        "nunca-indicaram": [
            """
            SELECT c.id, c.name FROM customers c
            WHERE EXISTS (SELECT 1 FROM orders p WHERE p.customer_id = c.id AND p.status <> 'cancelado')
              AND c.id NOT IN (SELECT referred_by FROM customers)
            ORDER BY c.id;
            """,
            """
            SELECT c.id, c.name FROM customers c
            WHERE EXISTS (SELECT 1 FROM orders p WHERE p.customer_id = c.id)
              AND NOT EXISTS (SELECT 1 FROM customers x WHERE x.referred_by = c.id)
            ORDER BY c.id;
            """,
            """
            SELECT c.id, c.name FROM customers c
            WHERE NOT EXISTS (SELECT 1 FROM customers x WHERE x.referred_by = c.id)
            ORDER BY c.id;
            """,
        ],
        "ultima-avaliacao": [
            """
            SELECT product_id, max(rating) AS rating, max(created_at) AS created_at, max(customer_id) AS customer_id
            FROM reviews GROUP BY product_id ORDER BY product_id;
            """,
            """
            SELECT DISTINCT ON (product_id) product_id, rating, created_at, customer_id
            FROM reviews ORDER BY product_id, created_at DESC, id;
            """,
            """
            SELECT DISTINCT ON (product_id) product_id, rating, created_at, customer_id
            FROM reviews ORDER BY product_id, created_at DESC;
            """,
            """
            SELECT product_id, rating, created_at, customer_id FROM (
              SELECT *, row_number() OVER (PARTITION BY product_id ORDER BY created_at DESC) AS n FROM reviews) x
            WHERE n = 1 ORDER BY product_id;
            """,
        ],
        "acima-da-media": [
            """
            SELECT p.name, p.category_id, p.price,
                   round((SELECT avg(x.price) FROM products x WHERE x.category_id = p.category_id), 2) AS category_avg
            FROM products p
            WHERE p.price >= (SELECT avg(x.price) FROM products x WHERE x.category_id = p.category_id);
            """,
            """
            SELECT p.name, p.category_id, p.price, round((SELECT avg(price) FROM products), 2) AS category_avg
            FROM products p WHERE p.price > (SELECT avg(price) FROM products);
            """,
            """
            SELECT p.name, p.category_id, p.price,
                   round((SELECT avg(x.price) FROM products x WHERE x.category_id = p.category_id AND x.active), 2) AS category_avg
            FROM products p
            WHERE p.price > (SELECT avg(x.price) FROM products x WHERE x.category_id = p.category_id AND x.active);
            """,
        ],
        "acima-do-ticket": [
            """
            WITH spent AS (
              SELECT p.customer_id, sum(i.quantity * i.unit_price) AS spent
              FROM orders p JOIN order_items i ON i.order_id = p.id
              WHERE p.status = 'entregue' GROUP BY p.customer_id)
            SELECT g.customer_id, c.name, g.spent FROM spent g JOIN customers c ON c.id = g.customer_id
            WHERE g.spent > (SELECT sum(spent) / (SELECT count(*) FROM customers) FROM spent)
            ORDER BY g.spent DESC;
            """,
            """
            WITH spent AS (
              SELECT p.customer_id, sum(i.quantity * i.unit_price) AS spent
              FROM orders p JOIN order_items i ON i.order_id = p.id
              GROUP BY p.customer_id)
            SELECT g.customer_id, c.name, g.spent FROM spent g JOIN customers c ON c.id = g.customer_id
            WHERE g.spent > (SELECT avg(spent) FROM spent)
            ORDER BY g.spent DESC;
            """,
        ],
        "top-vendidos": [
            """
            WITH sales AS (
              SELECT pr.category_id, pr.name AS product, sum(i.quantity) AS sold,
                     dense_rank() OVER (PARTITION BY pr.category_id ORDER BY sum(i.quantity) DESC) AS position
              FROM order_items i JOIN orders p ON p.id = i.order_id JOIN products pr ON pr.id = i.product_id
              WHERE p.status <> 'cancelado' GROUP BY pr.category_id, pr.name)
            SELECT category_id, product, sold, position FROM sales WHERE position <= 2
            ORDER BY category_id, position, product;
            """,
            """
            WITH sales AS (
              SELECT pr.category_id, pr.name AS product, sum(i.quantity) AS sold,
                     row_number() OVER (PARTITION BY pr.category_id ORDER BY sum(i.quantity) DESC) AS position
              FROM order_items i JOIN orders p ON p.id = i.order_id JOIN products pr ON pr.id = i.product_id
              WHERE p.status <> 'cancelado' GROUP BY pr.category_id, pr.name)
            SELECT category_id, product, sold, position FROM sales WHERE position <= 2
            ORDER BY category_id, position, product;
            """,
            """
            WITH sales AS (
              SELECT pr.category_id, pr.name AS product, sum(i.quantity) AS sold,
                     rank() OVER (PARTITION BY pr.category_id ORDER BY sum(i.quantity) DESC) AS position
              FROM order_items i JOIN products pr ON pr.id = i.product_id
              GROUP BY pr.category_id, pr.name)
            SELECT category_id, product, sold, position FROM sales WHERE position <= 2
            ORDER BY category_id, position, product;
            """,
        ],
        "receita-mensal": [
            """
            WITH revenue AS (
              SELECT date_trunc('month', p.created_at)::date AS month, sum(i.quantity * i.unit_price) AS revenue
              FROM orders p JOIN order_items i ON i.order_id = p.id
              WHERE p.status <> 'cancelado' AND p.created_at >= '2025-01-01' AND p.created_at < '2026-01-01'
              GROUP BY 1)
            SELECT month, revenue, sum(revenue) OVER (ORDER BY month) AS running,
                   revenue - lag(revenue) OVER (ORDER BY month) AS change
            FROM revenue ORDER BY month;
            """,
            """
            WITH months AS (
              SELECT m::date AS month FROM generate_series(date '2025-01-01', date '2025-12-01', interval '1 month') AS m
            ), revenue AS (
              SELECT date_trunc('month', p.created_at)::date AS month, sum(i.quantity * i.unit_price) AS revenue
              FROM orders p JOIN order_items i ON i.order_id = p.id
              WHERE p.status <> 'cancelado' GROUP BY 1)
            SELECT m.month, r.revenue, sum(r.revenue) OVER (ORDER BY m.month) AS running,
                   r.revenue - lag(r.revenue) OVER (ORDER BY m.month) AS change
            FROM months m LEFT JOIN revenue r USING (month) ORDER BY m.month;
            """,
            """
            WITH months AS (
              SELECT m::date AS month FROM generate_series(date '2025-01-01', date '2025-12-01', interval '1 month') AS m
            ), revenue AS (
              SELECT date_trunc('month', p.created_at)::date AS month, sum(i.quantity * i.unit_price) AS revenue
              FROM orders p JOIN order_items i ON i.order_id = p.id
              WHERE p.status <> 'cancelado' AND p.created_at BETWEEN '2025-01-01' AND '2025-12-31'
              GROUP BY 1
            ), base AS (
              SELECT m.month, coalesce(r.revenue, 0) AS revenue FROM months m LEFT JOIN revenue r USING (month))
            SELECT month, revenue, sum(revenue) OVER (ORDER BY month) AS running,
                   revenue - lag(revenue) OVER (ORDER BY month) AS change
            FROM base ORDER BY month;
            """,
            """
            WITH months AS (
              SELECT m::date AS month FROM generate_series(date '2025-01-01', date '2025-12-01', interval '1 month') AS m
            ), revenue AS (
              SELECT date_trunc('month', p.created_at)::date AS month, sum(i.quantity * i.unit_price) AS revenue
              FROM orders p JOIN order_items i ON i.order_id = p.id
              WHERE p.status <> 'cancelado' AND p.created_at BETWEEN '2025-01-01' AND '2025-12-31 23:59:59'
              GROUP BY 1
            ), base AS (
              SELECT m.month, coalesce(r.revenue, 0) AS revenue FROM months m LEFT JOIN revenue r USING (month))
            SELECT month, revenue, sum(revenue) OVER (ORDER BY month) AS running,
                   revenue - lag(revenue) OVER (ORDER BY month) AS change
            FROM base ORDER BY month;
            """,
        ],
        "janela-7-dias": [
            """
            WITH daily AS (
              SELECT p.created_at::date AS day, sum(i.quantity * i.unit_price) AS revenue
              FROM orders p JOIN order_items i ON i.order_id = p.id
              WHERE p.status <> 'cancelado' GROUP BY 1)
            SELECT day, revenue, sum(revenue) OVER (ORDER BY day ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS revenue_7d
            FROM daily ORDER BY day;
            """,
            """
            WITH daily AS (
              SELECT p.created_at::date AS day, sum(i.quantity * i.unit_price) AS revenue
              FROM orders p JOIN order_items i ON i.order_id = p.id
              WHERE p.status <> 'cancelado' GROUP BY 1)
            SELECT day, revenue,
                   sum(revenue) OVER (ORDER BY day RANGE BETWEEN interval '7 days' PRECEDING AND CURRENT ROW) AS revenue_7d
            FROM daily ORDER BY day;
            """,
        ],
        "subtotais": [
            """
            SELECT coalesce(c.state, 'TOTAL') AS state, coalesce(p.status, 'TOTAL') AS status, count(*) AS orders
            FROM orders p JOIN customers c ON c.id = p.customer_id
            WHERE p.status <> 'cancelado' GROUP BY ROLLUP (c.state, p.status);
            """,
            """
            SELECT CASE WHEN GROUPING(c.state) = 1 THEN 'TOTAL' ELSE c.state END AS state,
                   CASE WHEN GROUPING(p.status) = 1 THEN 'TOTAL' ELSE p.status END AS status, count(*) AS orders
            FROM orders p JOIN customers c ON c.id = p.customer_id
            WHERE p.status <> 'cancelado' GROUP BY CUBE (c.state, p.status);
            """,
        ],
        "organograma": [
            """
            WITH RECURSIVE org_chart AS (
              SELECT id, name, 0 AS level, name AS path FROM employees WHERE manager_id IS NULL
              UNION ALL
              SELECT f.id, f.name, o.level + 1, o.path || ' > ' || f.name
              FROM employees f JOIN org_chart o ON f.manager_id = o.id)
            SELECT id, name, level, path FROM org_chart ORDER BY path;
            """,
            """
            SELECT f.id, f.name, CASE WHEN g.id IS NULL THEN 1 ELSE 2 END AS level,
                   coalesce(g.name || ' > ', '') || f.name AS path
            FROM employees f LEFT JOIN employees g ON g.id = f.manager_id ORDER BY path;
            """,
        ],
        "cadeia-indicacoes": [
            """
            WITH RECURSIVE ancestors_up AS (
              SELECT c.id AS customer_id, c.name, c.referred_by, 1 AS distance
              FROM customers c WHERE c.id = (SELECT referred_by FROM customers WHERE id = 24)
              UNION
              SELECT c.id, c.name, c.referred_by, a.distance + 1
              FROM customers c JOIN ancestors_up a ON c.id = a.referred_by)
            SELECT customer_id, name, distance FROM ancestors_up ORDER BY distance;
            """,
            """
            WITH RECURSIVE ancestors_up AS (
              SELECT c.id AS customer_id, c.name, c.referred_by, 0 AS distance FROM customers c WHERE c.id = 24
              UNION ALL
              SELECT c.id, c.name, c.referred_by, a.distance + 1
              FROM customers c JOIN ancestors_up a ON c.id = a.referred_by
            ) CYCLE customer_id SET in_cycle USING path
            SELECT customer_id, name, distance FROM ancestors_up WHERE NOT in_cycle ORDER BY distance;
            """,
            """
            WITH RECURSIVE ancestors_up AS (
              SELECT c.id AS customer_id, c.name, c.referred_by, 1 AS distance
              FROM customers c WHERE c.id = (SELECT referred_by FROM customers WHERE id = 24)
              UNION ALL
              SELECT c.id, c.name, c.referred_by, a.distance + 1
              FROM customers c JOIN ancestors_up a ON c.id = a.referred_by WHERE a.distance < 4)
            SELECT customer_id, name, min(distance) AS distance
            FROM ancestors_up GROUP BY customer_id, name ORDER BY distance;
            """,
        ],
        "ultimos-pedidos": [
            """
            SELECT customer_id, order_id, created_at, total FROM (
              SELECT p.customer_id, p.id AS order_id, p.created_at, sum(i.quantity * i.unit_price) AS total,
                     row_number() OVER (PARTITION BY p.customer_id ORDER BY p.created_at DESC) AS n
              FROM orders p JOIN order_items i ON i.order_id = p.id
              GROUP BY p.customer_id, p.id, p.created_at) x
            WHERE n <= 2 ORDER BY customer_id, created_at DESC;
            """,
            """
            SELECT customer_id, order_id, created_at, total FROM (
              SELECT p.customer_id, p.id AS order_id, p.created_at,
                     (SELECT sum(quantity * unit_price) FROM order_items WHERE order_id = p.id) AS total,
                     row_number() OVER (PARTITION BY p.customer_id ORDER BY p.created_at DESC) AS n
              FROM orders p) x
            WHERE n <= 2 ORDER BY customer_id, created_at DESC;
            """,
            """
            SELECT c.id AS customer_id, p.id AS order_id, p.created_at, t.total
            FROM customers c
            CROSS JOIN LATERAL (SELECT id, created_at FROM orders WHERE customer_id = c.id ORDER BY created_at DESC LIMIT 2) p
            CROSS JOIN LATERAL (SELECT coalesce(sum(quantity), 0) AS total FROM order_items WHERE order_id = p.id) t
            ORDER BY customer_id, created_at DESC;
            """,
        ],
        "livros-longos": [
            """
            SELECT name, attributes ->> 'author' AS author, (attributes ->> 'pages')::int AS pages
            FROM products WHERE attributes ->> 'pages' > '350' AND NOT tags @> ARRAY['classico']
            ORDER BY pages DESC;
            """,
            """
            SELECT name, attributes ->> 'author' AS author, (attributes ->> 'pages')::int AS pages
            FROM products WHERE (attributes ->> 'pages')::int > 350
            ORDER BY pages DESC;
            """,
            """
            SELECT name, attributes ->> 'author' AS author, (attributes ->> 'pages')::int AS pages
            FROM products WHERE (attributes ->> 'pages')::int >= 350 AND NOT tags @> ARRAY['classico']
            ORDER BY pages DESC;
            """,
        ],
        "meses-seguidos": [
            """
            WITH islands AS (
              SELECT customer_id, date_trunc('month', created_at)::date AS month,
                     date_trunc('month', created_at)::date
                       - (row_number() OVER (PARTITION BY customer_id ORDER BY created_at)) * interval '1 month' AS key
              FROM orders WHERE status <> 'cancelado')
            SELECT customer_id, min(month) AS starts_at, max(month) AS ends_at, count(*) AS months
            FROM islands GROUP BY customer_id, key HAVING count(*) >= 3
            ORDER BY months DESC, customer_id, starts_at;
            """,
            """
            WITH m AS (
              SELECT DISTINCT customer_id, date_trunc('month', created_at)::date AS month
              FROM orders WHERE status <> 'cancelado')
            SELECT customer_id, min(month) AS starts_at, max(month) AS ends_at, count(*) AS months
            FROM m GROUP BY customer_id HAVING count(*) >= 3
            ORDER BY months DESC, customer_id, starts_at;
            """,
            """
            WITH m AS (
              SELECT DISTINCT customer_id, date_trunc('month', created_at)::date AS month
              FROM orders WHERE status <> 'cancelado'
            ), islands AS (
              SELECT customer_id, month,
                     extract(month FROM month) - row_number() OVER (PARTITION BY customer_id ORDER BY month) AS key
              FROM m)
            SELECT customer_id, min(month) AS starts_at, max(month) AS ends_at, count(*) AS months
            FROM islands GROUP BY customer_id, key HAVING count(*) >= 3
            ORDER BY months DESC, customer_id, starts_at;
            """,
        ],
        "cobrar-pendentes": [
            """
            INSERT INTO payments (id, order_id, method, value, paid_at)
            SELECT (SELECT count(*) FROM payments) + row_number() OVER (ORDER BY p.id),
                   p.id, 'pix', sum(i.quantity * i.unit_price), NULL
            FROM orders p JOIN order_items i ON i.order_id = p.id
            WHERE p.status = 'pendente' AND NOT EXISTS (SELECT 1 FROM payments x WHERE x.order_id = p.id)
            GROUP BY p.id RETURNING id, order_id, value;
            """,
            """
            INSERT INTO payments (id, order_id, method, value, paid_at)
            SELECT (SELECT max(id) FROM payments) + row_number() OVER (ORDER BY p.id),
                   p.id, 'pix', sum(i.quantity * i.unit_price), NULL
            FROM orders p JOIN order_items i ON i.order_id = p.id
            WHERE p.status = 'pendente'
            GROUP BY p.id RETURNING id, order_id, value;
            """,
            """
            INSERT INTO payments (id, order_id, method, value, paid_at)
            SELECT (SELECT max(id) FROM payments) + row_number() OVER (ORDER BY p.id),
                   p.id, 'pix', sum(i.quantity * i.unit_price), now()
            FROM orders p JOIN order_items i ON i.order_id = p.id
            WHERE p.status = 'pendente' AND NOT EXISTS (SELECT 1 FROM payments x WHERE x.order_id = p.id)
            GROUP BY p.id RETURNING id, order_id, value;
            """,
        ],
        "baixar-estoque": [
            """
            UPDATE products pr SET stock = pr.stock - v.sold
            FROM (SELECT i.product_id, sum(i.quantity) AS sold
                  FROM order_items i JOIN orders p ON p.id = i.order_id
                  WHERE p.status = 'pago' GROUP BY i.product_id) v
            WHERE v.product_id = pr.id;
            """,
            """
            UPDATE products pr SET stock = greatest(pr.stock - i.quantity, 0)
            FROM order_items i JOIN orders p ON p.id = i.order_id
            WHERE p.status = 'pago' AND i.product_id = pr.id;
            """,
        ],
        "arquivar-avaliacoes": [
            """
            INSERT INTO reviews_archive (id, product_id, rating)
            SELECT id, product_id, rating FROM reviews WHERE rating <= 2 AND created_at < '2025-07-01';
            DELETE FROM reviews WHERE rating <= 2 AND created_at < '2025-07-01';
            """,
            """
            WITH deleted AS (
              DELETE FROM reviews WHERE rating <= 2 AND created_at <= '2025-07-01' RETURNING id, product_id, rating)
            INSERT INTO reviews_archive (id, product_id, rating) SELECT id, product_id, rating FROM deleted;
            """,
            """
            WITH deleted AS (
              DELETE FROM reviews WHERE rating < 2 AND created_at < '2025-07-01' RETURNING id, product_id, rating)
            INSERT INTO reviews_archive (id, product_id, rating) SELECT id, product_id, rating FROM deleted;
            """,
        ],
        "upsert-vendas": [
            """
            INSERT INTO product_sales (product_id, units, updated_at)
            SELECT i.product_id, sum(i.quantity), date '2025-12-31'
            FROM order_items i JOIN orders p ON p.id = i.order_id
            WHERE p.created_at >= '2025-12-01' AND p.created_at < '2026-01-01' AND p.status <> 'cancelado'
            GROUP BY i.product_id
            ON CONFLICT (product_id) DO UPDATE
            SET units = EXCLUDED.units, updated_at = EXCLUDED.updated_at;
            """,
            """
            INSERT INTO product_sales (product_id, units, updated_at)
            SELECT i.product_id, sum(i.quantity), date '2025-12-31'
            FROM order_items i JOIN orders p ON p.id = i.order_id
            WHERE p.created_at >= '2025-12-01' AND p.created_at < '2026-01-01'
            GROUP BY i.product_id
            ON CONFLICT (product_id) DO UPDATE
            SET units = product_sales.units + EXCLUDED.units, updated_at = EXCLUDED.updated_at;
            """,
            """
            INSERT INTO product_sales (product_id, units, updated_at)
            SELECT i.product_id, sum(i.quantity), date '2025-12-31'
            FROM order_items i JOIN orders p ON p.id = i.order_id
            WHERE p.created_at >= '2025-12-01' AND p.created_at < '2026-01-01' AND p.status <> 'cancelado'
            GROUP BY i.product_id
            ON CONFLICT (product_id) DO NOTHING;
            """,
            """
            INSERT INTO product_sales (product_id, units, updated_at)
            SELECT i.product_id, sum(i.quantity), date '2025-12-31'
            FROM order_items i JOIN orders p ON p.id = i.order_id
            WHERE p.created_at BETWEEN '2025-12-01' AND '2025-12-31' AND p.status <> 'cancelado'
            GROUP BY i.product_id
            ON CONFLICT (product_id) DO UPDATE
            SET units = product_sales.units + EXCLUDED.units, updated_at = EXCLUDED.updated_at;
            """,
            """
            INSERT INTO product_sales (product_id, units, updated_at)
            SELECT i.product_id, sum(i.quantity), date '2025-12-31'
            FROM order_items i JOIN orders p ON p.id = i.order_id
            WHERE p.created_at BETWEEN '2025-12-01' AND '2025-12-31 23:59:59' AND p.status <> 'cancelado'
            GROUP BY i.product_id
            ON CONFLICT (product_id) DO UPDATE
            SET units = product_sales.units + EXCLUDED.units, updated_at = EXCLUDED.updated_at;
            """,
        ],
        "sincronizar-catalogo": [
            """
            MERGE INTO products p USING feed_books f ON f.product_id = p.id
            WHEN MATCHED THEN UPDATE SET price = f.price, stock = f.stock
            WHEN NOT MATCHED THEN INSERT (id, name, category_id, price, stock)
              VALUES (f.product_id, f.name, f.category_id, f.price, f.stock)
            WHEN NOT MATCHED BY SOURCE AND p.category_id IN (12, 13) AND p.active THEN UPDATE SET active = false
            RETURNING merge_action() AS action, p.id;
            """,
            """
            MERGE INTO products p USING feed_books f ON f.product_id = p.id
            WHEN MATCHED AND (p.price, p.stock) IS DISTINCT FROM (f.price, f.stock) THEN
              UPDATE SET price = f.price, stock = f.stock
            WHEN NOT MATCHED THEN INSERT (id, name, category_id, price, stock)
              VALUES (f.product_id, f.name, f.category_id, f.price, f.stock)
            WHEN NOT MATCHED BY SOURCE AND p.active THEN UPDATE SET active = false
            RETURNING merge_action() AS action, p.id;
            """,
            """
            MERGE INTO products p USING feed_books f ON f.product_id = p.id
            WHEN MATCHED AND (p.price, p.stock) IS DISTINCT FROM (f.price, f.stock) THEN
              UPDATE SET price = f.price, stock = f.stock
            WHEN NOT MATCHED THEN INSERT (id, name, category_id, price, stock)
              VALUES (f.product_id, f.name, f.category_id, f.price, f.stock)
            WHEN NOT MATCHED BY SOURCE AND p.category_id IN (12, 13) THEN UPDATE SET active = false
            RETURNING merge_action() AS action, p.id;
            """,
        ],
        "tabela-cupons": [
            """
            CREATE TABLE coupons (
              code text NOT NULL UNIQUE, discount_pct int NOT NULL CHECK (discount_pct BETWEEN 1 AND 90),
              valid_de date NOT NULL, valid_until date NOT NULL, maximum_usage int CHECK (maximum_usage > 0),
              category_id int REFERENCES categories (id), CHECK (valid_until > valid_de));
            """,
            """
            CREATE TABLE coupons (
              code text NOT NULL, discount_pct int NOT NULL CHECK (discount_pct BETWEEN 1 AND 90),
              valid_de date NOT NULL, valid_until date NOT NULL, maximum_usage int CHECK (maximum_usage > 0),
              category_id int REFERENCES categories (id), CHECK (valid_until >= valid_de));
            CREATE UNIQUE INDEX coupons_code_key ON coupons (lower(code));
            """,
            """
            CREATE TABLE coupons (
              code text NOT NULL, discount_pct int CHECK (discount_pct > 0 AND discount_pct < 90),
              valid_de date NOT NULL, valid_until date NOT NULL, maximum_usage int CHECK (maximum_usage > 0),
              category_id int REFERENCES categories (id), CHECK (valid_until > valid_de));
            CREATE UNIQUE INDEX coupons_code_key ON coupons (lower(code));
            """,
        ],
        "reservas-sala": [
            """
            CREATE TABLE bookings (
              id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, room int NOT NULL,
              employee_id int NOT NULL REFERENCES employees (id), period tstzrange NOT NULL,
              CHECK (NOT isempty(period) AND NOT lower_inf(period) AND NOT upper_inf(period)),
              EXCLUDE USING gist (period WITH &&));
            """,
            """
            CREATE TABLE bookings (
              id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, room int NOT NULL,
              employee_id int NOT NULL REFERENCES employees (id), period tstzrange NOT NULL,
              EXCLUDE USING gist (room WITH =, period WITH &&));
            """,
            """
            CREATE TABLE bookings (
              id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, room int NOT NULL,
              employee_id int NOT NULL REFERENCES employees (id), period tstzrange NOT NULL,
              CHECK (NOT isempty(period) AND NOT lower_inf(period) AND NOT upper_inf(period)),
              UNIQUE (room, period));
            """,
            """
            CREATE TABLE bookings (
              id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, room int,
              employee_id int NOT NULL REFERENCES employees (id), period tstzrange NOT NULL,
              CHECK (NOT isempty(period) AND NOT lower_inf(period) AND NOT upper_inf(period)),
              EXCLUDE USING gist (room WITH =, period WITH &&));
            """,
            """
            CREATE TABLE bookings (
              id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, room int NOT NULL,
              employee_id int REFERENCES employees (id), period tstzrange NOT NULL,
              CHECK (NOT isempty(period) AND NOT lower_inf(period) AND NOT upper_inf(period)),
              EXCLUDE USING gist (room WITH =, period WITH &&));
            """,
        ],
        "tags-normalizadas": [
            """
            CREATE TABLE tags (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, name text NOT NULL UNIQUE);
            CREATE TABLE product_tags (
              product_id int NOT NULL REFERENCES products (id), tag_id int NOT NULL REFERENCES tags (id));
            INSERT INTO tags (name) SELECT DISTINCT unnest(tags) FROM products;
            INSERT INTO product_tags (product_id, tag_id)
            SELECT p.id, t.id FROM products p CROSS JOIN LATERAL unnest(p.tags) AS u(name) JOIN tags t ON t.name = u.name;
            """,
            """
            CREATE TABLE tags (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, name text NOT NULL);
            CREATE TABLE product_tags (
              product_id int NOT NULL REFERENCES products (id), tag_id int NOT NULL REFERENCES tags (id),
              PRIMARY KEY (product_id, tag_id));
            INSERT INTO tags (name) SELECT DISTINCT unnest(tags) FROM products;
            INSERT INTO product_tags (product_id, tag_id)
            SELECT DISTINCT p.id, t.id FROM products p CROSS JOIN LATERAL unnest(p.tags) AS u(name) JOIN tags t ON t.name = u.name;
            """,
            """
            CREATE TABLE tags (id int PRIMARY KEY, name text NOT NULL UNIQUE);
            CREATE TABLE product_tags (
              product_id int NOT NULL REFERENCES products (id), tag_id int NOT NULL REFERENCES tags (id),
              PRIMARY KEY (product_id, tag_id));
            INSERT INTO tags (id, name) SELECT row_number() OVER (), name FROM (SELECT DISTINCT unnest(tags) AS name FROM products) x;
            INSERT INTO product_tags (product_id, tag_id)
            SELECT DISTINCT p.id, t.id FROM products p CROSS JOIN LATERAL unnest(p.tags) AS u(name) JOIN tags t ON t.name = u.name;
            """,
            """
            CREATE TABLE tags (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, name text UNIQUE);
            CREATE TABLE product_tags (
              product_id int NOT NULL REFERENCES products (id), tag_id int NOT NULL REFERENCES tags (id),
              UNIQUE (product_id, tag_id));
            INSERT INTO tags (name) SELECT DISTINCT unnest(tags) FROM products;
            INSERT INTO product_tags (product_id, tag_id)
            SELECT DISTINCT p.id, t.id FROM products p CROSS JOIN LATERAL unnest(p.tags) AS u(name) JOIN tags t ON t.name = u.name;
            """,
            """
            CREATE TABLE tags (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, name text NOT NULL UNIQUE);
            CREATE TABLE product_tags (
              product_id int REFERENCES products (id), tag_id int NOT NULL REFERENCES tags (id),
              UNIQUE (product_id, tag_id));
            INSERT INTO tags (name) SELECT DISTINCT unnest(tags) FROM products;
            INSERT INTO product_tags (product_id, tag_id)
            SELECT DISTINCT p.id, t.id FROM products p CROSS JOIN LATERAL unnest(p.tags) AS u(name) JOIN tags t ON t.name = u.name;
            """,
            """
            CREATE TABLE tags (id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, name text NOT NULL UNIQUE);
            CREATE TABLE product_tags (
              product_id int NOT NULL REFERENCES products (id), tag_id int REFERENCES tags (id),
              UNIQUE (product_id, tag_id));
            INSERT INTO tags (name) SELECT DISTINCT unnest(tags) FROM products;
            INSERT INTO product_tags (product_id, tag_id)
            SELECT DISTINCT p.id, t.id FROM products p CROSS JOIN LATERAL unnest(p.tags) AS u(name) JOIN tags t ON t.name = u.name;
            """,
        ],
        "indice-cobertura": [
            "CREATE INDEX sales_statement_idx ON sales (user_id, created_at);",
            "CREATE INDEX sales_statement_idx ON sales (created_at, user_id) INCLUDE (total);",
            "CREATE INDEX sales_statement_idx ON sales (user_id) INCLUDE (created_at, total);",
        ],
        "sargable": [
            "SELECT id, total FROM sales WHERE created_at BETWEEN '2025-03-01' AND '2025-03-31' AND channel = 'parceiro';",
            "SELECT id, total FROM sales WHERE created_at >= '2025-03-01' AND created_at <= '2025-04-01' AND channel = 'parceiro';",
            "SELECT id, total FROM sales WHERE to_char(created_at, 'YYYY-MM') = '2025-03' AND channel = 'parceiro';",
        ],
        "email-sem-caixa": [
            "CREATE INDEX users_email_lower_idx ON users (lower(email));",
            "CREATE UNIQUE INDEX users_email_upper_key ON users (upper(email));",
        ],
        "indice-parcial": [
            "CREATE INDEX sales_pending_idx ON sales (status, created_at);",
            "CREATE INDEX sales_pending_idx ON sales (id) WHERE status = 'pendente';",
        ],
        "fk-sem-indice": [
            "CREATE INDEX returns_reason_sale_idx ON returns (reason, sale_id);",
            "CREATE INDEX sales_user_created_idx ON sales (user_id, created_at);",
        ],
        "keyset": [
            """
            CREATE INDEX sales_created_at_id_idx ON sales (created_at, id);
            DROP INDEX sales_created_at_idx;
            PREPARE next_page(timestamptz, int) AS
            SELECT id, created_at, total FROM sales WHERE created_at > $1 ORDER BY created_at, id LIMIT 20;
            """,
            """
            CREATE INDEX sales_created_at_id_idx ON sales (created_at, id);
            DROP INDEX sales_created_at_idx;
            PREPARE next_page(timestamptz, int) AS
            SELECT id, created_at, total FROM sales WHERE created_at >= $1 AND id > $2 ORDER BY created_at, id LIMIT 20;
            """,
            """
            PREPARE next_page(timestamptz, int) AS
            SELECT id, created_at, total FROM sales WHERE (created_at, id) > ($1, $2) ORDER BY created_at, id LIMIT 20;
            """,
            """
            CREATE INDEX sales_created_at_id_idx ON sales (created_at, id);
            DROP INDEX sales_created_at_idx;
            PREPARE next_page(timestamptz, int) AS
            SELECT id, created_at, total FROM sales WHERE (created_at, id) > ($1, $2) ORDER BY created_at LIMIT 20;
            """,
        ],
    ]

    /// Guide exercises whose grading once accepted a wrong answer, or that were rewritten and need
    /// to prove they still reject the likely mistake.
    static let guide: [String: [String]] = [
        "c01-e3": [
            "SELECT id, name FROM products WHERE 'premium' = ANY (tags);",
            "SELECT id, name FROM products WHERE tags @> ARRAY['premium'];",
        ],
        "c01-e12": [
            "SELECT DISTINCT status FROM orders;",
            "SELECT status FROM orders GROUP BY status;",
        ],
        "c04-e9": [
            "SELECT method, sum(value) AS total, round(100 * sum(value) / (SELECT sum(value) FROM payments WHERE paid_at IS NOT NULL), 1) AS pct FROM payments WHERE paid_at IS NOT NULL GROUP BY method;",
        ],
        "c08-e1": [
            "SELECT name, department, salary, (SELECT max(x.salary) FROM employees x WHERE x.department = f.department) AS dept_highest FROM employees f;",
        ],
        "c08-e2": [
            "SELECT state, count(*) AS customers, round(100.0 * count(*) / (SELECT count(*) FROM customers WHERE state IS NOT NULL), 1) AS pct FROM customers WHERE state IS NOT NULL GROUP BY state;",
        ],
        "c14-e6": [
            "SELECT count(*) AS n FROM users WHERE email LIKE 'usuario9%';",
        ],
        "c16-e10": [
            "SELECT id, created_at, total FROM sales ORDER BY created_at, id LIMIT 10 OFFSET (SELECT count(*) FROM sales WHERE (created_at, id) <= (SELECT created_at, id FROM sales WHERE id = 50001));",
        ],
        "c21-e17": [
            "SELECT id, CASE WHEN stock <> 0 THEN 1000 / stock END AS ratio FROM products;",
        ],
        "c33-e2": [
            "SELECT relname, relnatts AS columns FROM pg_class WHERE relname IN ('pg_class', 'pg_attribute', 'pg_type', 'pg_proc') AND relnamespace = 'pg_catalog'::regnamespace;",
        ],
        // The xmin itself (which is never visible) and the xmax in place of xmin − 1.
        "c18-e19": [
            """
            SELECT pg_visible_in_snapshot(pg_current_xact_id(), pg_current_snapshot()) AS own,
                   pg_visible_in_snapshot(pg_snapshot_xmin(pg_current_snapshot()), pg_current_snapshot()) AS previous;
            """,
            """
            SELECT pg_visible_in_snapshot(pg_current_xact_id(), pg_current_snapshot()) AS own,
                   pg_visible_in_snapshot(pg_snapshot_xmax(pg_current_snapshot()), pg_current_snapshot()) AS previous;
            """,
        ],
        "c17-e16": [
            """
            SELECT c.state, count(*) AS orders, round(100.0 * count(*) / sum(count(*)) OVER (), 1) AS pct
            FROM public.orders p JOIN public.customers c ON c.id = p.customer_id
            WHERE c.state IS NOT NULL GROUP BY c.state ORDER BY pct, state;
            """,
            """
            SELECT c.state, count(*) AS orders, round(100.0 * count(*) / sum(count(*)) OVER (), 1) AS pct
            FROM public.orders p JOIN public.customers c ON c.id = p.customer_id
            WHERE c.state IS NOT NULL GROUP BY c.state ORDER BY pct DESC, state DESC;
            """,
        ],
        // Those who never bought vanished without the grading noticing: INNER JOIN in place of LEFT.
        "c05-e12": [
            """
            WITH it AS (
              SELECT p.customer_id, count(*) AS items
              FROM orders p JOIN order_items i ON i.order_id = p.id GROUP BY p.customer_id
            ), pg AS (
              SELECT p.customer_id, sum(g.value) AS total
              FROM orders p JOIN payments g ON g.order_id = p.id GROUP BY p.customer_id
            )
            SELECT it.customer_id, it.items, COALESCE(pg.total, 0) AS total_paid
            FROM it LEFT JOIN pg ON pg.customer_id = it.customer_id;
            """,
            """
            WITH it AS (
              SELECT p.customer_id, count(*) AS items
              FROM orders p JOIN order_items i ON i.order_id = p.id GROUP BY p.customer_id
            ), pg AS (
              SELECT p.customer_id, sum(g.value) AS total
              FROM orders p JOIN payments g ON g.order_id = p.id GROUP BY p.customer_id
            )
            SELECT c.id AS customer_id, it.items, pg.total AS total_paid
            FROM customers c LEFT JOIN it ON it.customer_id = c.id LEFT JOIN pg ON pg.customer_id = c.id;
            """,
        ],
        // Without the LEFT JOINs, whoever only referred people who didn't buy in December vanishes;
        // with count(*), every referral becomes a buyer.
        "c05-e15": [
            """
            WITH revenue AS (
              SELECT p.customer_id, sum(pg.value) AS value
              FROM orders p JOIN payments pg ON pg.order_id = p.id
              WHERE pg.paid_at IS NOT NULL AND p.created_at >= '2025-12-01' AND p.created_at < '2026-01-01'
              GROUP BY p.customer_id
            )
            SELECT ind.name AS referrer, count(*) AS referred_customers, count(*) AS buying_referrals,
                   COALESCE(sum(r.value), 0) AS referred_revenue
            FROM customers ind JOIN customers c ON c.referred_by = ind.id
            LEFT JOIN revenue r ON r.customer_id = c.id
            GROUP BY ind.id, ind.name;
            """,
            """
            WITH revenue AS (
              SELECT p.customer_id, sum(pg.value) AS value
              FROM orders p JOIN payments pg ON pg.order_id = p.id
              WHERE pg.paid_at IS NOT NULL AND p.created_at >= '2025-12-01' AND p.created_at < '2026-01-01'
              GROUP BY p.customer_id
            )
            SELECT ind.name AS referrer, count(*) AS referred_customers, count(r.customer_id) AS buying_referrals,
                   sum(r.value) AS referred_revenue
            FROM customers ind JOIN customers c ON c.referred_by = ind.id
            JOIN revenue r ON r.customer_id = c.id
            GROUP BY ind.id, ind.name;
            """,
        ],
        // Someone who only reviewed, without ever buying furniture, doesn't count: the purchase
        // EXISTS had to make a difference.
        "c05-e17": [
            """
            SELECT c.id, c.name FROM customers c
            WHERE EXISTS (SELECT 1 FROM orders p WHERE p.customer_id = c.id)
              AND NOT EXISTS (SELECT 1 FROM reviews a JOIN products pr ON pr.id = a.product_id
                              WHERE a.customer_id = c.id AND pr.category_id = 9);
            """,
            """
            SELECT DISTINCT c.id, c.name
            FROM customers c
            JOIN orders p ON p.customer_id = c.id
            JOIN order_items i ON i.order_id = p.id
            JOIN products pr ON pr.id = i.product_id AND pr.category_id = 9;
            """,
        ],
        // The empty bracket vanished, and BETWEEN counted twice whoever is on the boundary.
        "c05-e22": [
            """
            SELECT f.range, count(fu.id) AS employees
            FROM (VALUES ('abaixo de 2,5k', 0, 2500), ('2,5k a 12,5k', 2500, 12500), ('de 12,5k em diante', 12500, 1000000))
                 AS f(range, lo, hi)
            JOIN employees fu ON fu.salary >= f.lo AND fu.salary < f.hi
            GROUP BY f.range;
            """,
            """
            SELECT f.range, count(fu.id) AS employees
            FROM (VALUES ('abaixo de 2,5k', 0, 2500), ('2,5k a 12,5k', 2500, 12500), ('de 12,5k em diante', 12500, 1000000))
                 AS f(range, lo, hi)
            LEFT JOIN employees fu ON fu.salary BETWEEN f.lo AND f.hi
            GROUP BY f.range;
            """,
            """
            SELECT f.range, count(*) AS employees
            FROM (VALUES ('abaixo de 2,5k', 0, 2500), ('2,5k a 12,5k', 2500, 12500), ('de 12,5k em diante', 12500, 1000000))
                 AS f(range, lo, hi)
            LEFT JOIN employees fu ON fu.salary >= f.lo AND fu.salary < f.hi
            GROUP BY f.range;
            """,
        ],
        // Only the weeks with orders.
        "c05-e28": [
            """
            SELECT date_trunc('week', created_at)::date AS week, count(*) AS orders
            FROM orders WHERE created_at >= '2025-09-29' AND created_at < '2026-01-12'
            GROUP BY 1 ORDER BY 1;
            """,
        ],
        "c06-e25": [
            """
            WITH u AS (
              SELECT p.customer_id, count(*) AS orders, sum(n.units) AS units
              FROM orders p
              JOIN (SELECT order_id, sum(quantity) AS units FROM order_items GROUP BY order_id) n ON n.order_id = p.id
              GROUP BY p.customer_id
            ), a AS (SELECT customer_id, count(*) AS reviews FROM reviews GROUP BY customer_id)
            SELECT u.customer_id, u.orders, u.units, COALESCE(a.reviews, 0) AS reviews
            FROM u LEFT JOIN a ON a.customer_id = u.customer_id;
            """,
        ],
        // No pending Pix exceeded the largest paid Pix, and forgetting the inner filter gave the same result.
        "c07-e3": [
            """
            UPDATE payments SET paid_at = NULL WHERE method = 'pix' AND value > 13000;

            SELECT id, method, value
            FROM payments
            WHERE paid_at IS NOT NULL
              AND value > (SELECT max(value) FROM payments
                           WHERE method = 'pix');
            """,
            """
            UPDATE payments SET paid_at = NULL WHERE method = 'pix' AND value > 13000;

            SELECT id, method, value
            FROM payments
            WHERE value > (SELECT max(value) FROM payments
                           WHERE method = 'pix' AND paid_at IS NOT NULL);
            """,
        ],
        "c07-e12": [
            """
            SELECT it.customer_id, it.total_items, pg.total_paid
            FROM (SELECT p.customer_id, sum(i.quantity * i.unit_price) AS total_items
                  FROM order_items i JOIN orders p ON p.id = i.order_id GROUP BY p.customer_id) it
            LEFT JOIN (SELECT p.customer_id, sum(g.value) AS total_paid
                       FROM payments g JOIN orders p ON p.id = g.order_id GROUP BY p.customer_id) pg
                   ON pg.customer_id = it.customer_id;
            """,
        ],
        // The status in WHERE, which the statement says to avoid, and the canceled one counted.
        "c07-e27": [
            """
            SELECT d::date AS day, count(p.id) AS orders
            FROM generate_series(timestamp '2025-05-01', timestamp '2025-05-31', interval '1 day') AS d
            LEFT JOIN orders p ON p.created_at >= d AND p.created_at < d + interval '1 day'
            WHERE p.status <> 'cancelado' OR p.status IS NULL
            GROUP BY d ORDER BY d;
            """,
            """
            SELECT d::date AS day, count(p.id) AS orders
            FROM generate_series(timestamp '2025-05-01', timestamp '2025-05-31', interval '1 day') AS d
            LEFT JOIN orders p ON p.created_at >= d AND p.created_at < d + interval '1 day'
            GROUP BY d ORDER BY d;
            """,
        ],
        // rank skips after the tie; row_number doesn't even tie.
        "c08-e4": [
            """
            SELECT department, name, salary,
                   rank() OVER (PARTITION BY department ORDER BY salary) AS position
            FROM employees;
            """,
            """
            SELECT department, name, salary,
                   row_number() OVER (PARTITION BY department ORDER BY salary) AS position
            FROM employees;
            """,
        ],
        "c09-e16": [
            """
            SELECT f.range, count(p.id) AS products
            FROM (VALUES ('até 199', 0, 199), ('199 a 10999', 199, 10999), ('acima de 10999', 10999, 1000000000))
                 AS f(range, minimum, maximum)
            JOIN products p ON p.price > f.minimum AND p.price <= f.maximum
            GROUP BY f.range;
            """,
            """
            SELECT f.range, count(p.id) AS products
            FROM (VALUES ('até 199', 0, 199), ('199 a 10999', 199, 10999), ('acima de 10999', 10999, 1000000000))
                 AS f(range, minimum, maximum)
            LEFT JOIN products p ON p.price >= f.minimum AND p.price < f.maximum
            GROUP BY f.range;
            """,
        ],
        // No customer's data changed between orders: without the DESC on the date, or without the
        // sku, the result was the same.
        "c11-e16": [
            """
            SELECT DISTINCT ON (customer_email)
                   customer_email AS email, customer_name AS name, customer_city AS city, customer_state AS state,
                   order_id, sku
            FROM dirty_flat_sheet
            ORDER BY customer_email, order_date, order_id DESC, sku DESC;
            """,
            """
            SELECT DISTINCT ON (customer_email)
                   customer_email AS email, customer_name AS name, customer_city AS city, customer_state AS state,
                   order_id, sku
            FROM dirty_flat_sheet
            ORDER BY customer_email, order_date DESC, order_id DESC, sku;
            """,
        ],
        // Without a root that was a leaf, the INNER JOIN passed.
        "c12-e7": [
            """
            INSERT INTO cat_nested VALUES (16, 'Vale-presente', 31, 32);

            SELECT n.name, count(a.id) AS depth
            FROM cat_nested n
            JOIN cat_nested a ON a.lft < n.lft AND a.rgt > n.rgt
            WHERE n.rgt = n.lft + 1
            GROUP BY n.id, n.name;
            """,
        ],
        // Only product 23 was checked: closing the validity of all of them passed.
        "c12-e21": [
            """
            UPDATE price_hist
            SET valid_period = tstzrange(lower(valid_period), '2025-10-01 00:00-03')
            WHERE upper_inf(valid_period);
            INSERT INTO price_hist VALUES (23, 279.00, '[2025-10-01 00:00-03,)');
            """,
        ],
        // There was only employee 8, and forgetting the filter passed.
        "c12-e22": [
            """
            INSERT INTO salaries_bitemporal VALUES (9, 9000, '[2025-01-01,)', '[2025-01-05 10:00-03,)');

            SELECT d.date_ref,
                   (SELECT salary FROM salaries_bitemporal s
                     WHERE s.valid @> d.date_ref
                       AND s.recorded @> timestamptz '2025-03-01 12:00-03') AS in_march,
                   (SELECT salary FROM salaries_bitemporal s
                     WHERE s.valid @> d.date_ref AND upper_inf(s.recorded)) AS today
            FROM (VALUES (date '2025-01-20'), (date '2025-02-20')) AS d(date_ref);
            """,
        ],
        // Without a tenant with no orders, the INNER JOIN and count(*) passed.
        "c12-e25": [
            """
            INSERT INTO tenants VALUES (3, 'Loja Cais');

            SELECT t.name AS tenant, count(p.id) AS orders, coalesce(sum(p.total), 0) AS total
            FROM tenants t
            JOIN mt_orders p ON p.tenant_id = t.id
            GROUP BY t.id, t.name;
            """,
            """
            INSERT INTO tenants VALUES (3, 'Loja Cais');

            SELECT t.name AS tenant, count(*) AS orders, coalesce(sum(p.total), 0) AS total
            FROM tenants t
            LEFT JOIN mt_orders p ON p.tenant_id = t.id
            GROUP BY t.id, t.name;
            """,
        ],
        // On the old date no subscription was about to start, and looking only at the end passed.
        "c13-e15": [
            """
            SELECT count(*) AS active_count, round(avg(nullif(discount, -1)), 2) AS avg_discount
            FROM subscriptions
            WHERE ends_at > '2025-04-30';
            """,
            """
            SELECT count(*) AS active_count, round(avg(nullif(discount, -1)), 2) AS avg_discount
            FROM subscriptions
            WHERE starts_at <= '2025-04-30' AND ends_at >= '2025-04-30';
            """,
        ],
        // There is no order before 2025: in a first quarter, leaving out the lower bound passed.
        "c13-e18": [
            """
            SELECT count(*) AS orders FROM orders WHERE created_at < '2025-03-01';
            """,
        ],
        "c13-e21": [
            """
            WITH ord AS (SELECT customer_id, count(*) AS orders FROM orders GROUP BY customer_id),
                 pay AS (SELECT p.customer_id, sum(pg.value) AS total
                         FROM payments pg JOIN orders p ON p.id = pg.order_id
                         WHERE pg.paid_at IS NOT NULL GROUP BY p.customer_id),
                 av  AS (SELECT customer_id, count(*) AS n FROM reviews GROUP BY customer_id)
            SELECT ord.customer_id AS id, ord.orders, coalesce(pay.total, 0) AS total_paid, coalesce(av.n, 0) AS reviews
            FROM ord LEFT JOIN pay ON pay.customer_id = ord.customer_id LEFT JOIN av ON av.customer_id = ord.customer_id;
            """,
        ],
        // Without the minimum amount, or without the user, the answer was true all the same.
        "c16-e16": [
            "SELECT EXISTS (SELECT 1 FROM sales WHERE user_id = 42) AS has;",
            "SELECT EXISTS (SELECT 1 FROM sales WHERE total > 480) AS has;",
        ],
        // Without the balance guard, Carla's account went to -50 and the CHECK refused everything.
        "c18-e10": [
            """
            UPDATE accounts SET balance = balance - 300
            WHERE id IN (2, 3)
            RETURNING id, balance;
            """,
            """
            UPDATE accounts SET balance = greatest(balance - 300, 0)
            WHERE id IN (2, 3)
            RETURNING id, balance;
            """,
        ],
        // CAN-001 changed after the read: without the version in WHERE, the sale is written over it.
        "c18-e11": [
            """
            UPDATE stock
            SET quantity = quantity - 3, version = version + 1
            WHERE sku IN ('CAD-002', 'CAN-001')
            RETURNING sku, quantity, version;
            """,
        ],
        // With balance to spare, transferring without the guard passed.
        "c18-e13": [
            """
            WITH debit AS (
              UPDATE accounts SET balance = balance - 300
              WHERE id IN (2, 3)
              RETURNING id
            ), credit AS (
              UPDATE accounts SET balance = balance + 300 * (SELECT count(*) FROM debit)
              WHERE id = 1
            )
            INSERT INTO transfers (from_account, to_account, value)
            SELECT id, 1, 300 FROM debit;
            """,
            """
            WITH debit AS (
              UPDATE accounts SET balance = balance - 300
              WHERE id IN (2, 3) AND balance >= 300
              RETURNING id
            ), credit AS (
              UPDATE accounts SET balance = balance + 600
              WHERE id = 1
            )
            INSERT INTO transfers (from_account, to_account, value)
            SELECT id, 1, 300 FROM debit;
            """,
            """
            WITH debit AS (
              UPDATE accounts SET balance = balance - 300
              WHERE id IN (2, 3) AND balance >= 300
              RETURNING id
            ), credit AS (
              UPDATE accounts SET balance = balance + 300 * (SELECT count(*) FROM debit)
              WHERE id = 1
            )
            INSERT INTO transfers (from_account, to_account, value)
            VALUES (2, 1, 300), (3, 1, 300);
            """,
        ],
        // The types were the same without the customer filter.
        "c21-e19": [
            """
            DEALLOCATE ALL;
            PREPARE customer_orders(int) AS
              SELECT id, status FROM orders;
            """,
            """
            DEALLOCATE ALL;
            PREPARE customer_orders(int) AS
              SELECT id, status FROM orders WHERE customer_id = 1;
            """,
        ],
        // With two rows, counting xmin without DISTINCT also gave 2.
        "c21-e23": [
            """
            UPDATE products SET stock = stock WHERE id IN (1, 3);
            SAVEPOINT s;
            UPDATE products SET stock = stock WHERE id = 2;
            SELECT count(xmin::text) AS xids FROM products WHERE id IN (1, 2, 3);
            """,
        ],
        // Not emptying the memtable passed, because the checker already emptied it.
        "c23-e17": [
            """
            CREATE FUNCTION lsm_recover() RETURNS void LANGUAGE sql AS $$
              INSERT INTO memtable (k, v, seq, tombstone)
              SELECT DISTINCT ON (k) k, v, seq, op = 'del'
              FROM lsm_wal
              ORDER BY k, seq DESC;
            $$;
            """,
        ],
        // Without CHECK OPTION, or without the SP filter, the statement's insert passed just the same.
        "c26-e4": [
            """
            CREATE VIEW v_customers_sp AS
            SELECT id, name, email, city, state, created_at FROM customers WHERE state = 'SP';
            INSERT INTO v_customers_sp VALUES (100, 'Rita Melo', 'rita@email.com', 'Santos', 'SP', '2025-10-01');
            UPDATE v_customers_sp SET city = 'Guarulhos' WHERE id = 4;
            """,
            """
            CREATE VIEW v_customers_sp AS
            SELECT id, name, email, city, state, created_at FROM customers;
            INSERT INTO v_customers_sp VALUES (100, 'Rita Melo', 'rita@email.com', 'Santos', 'SP', '2025-10-01');
            UPDATE v_customers_sp SET city = 'Guarulhos' WHERE id = 4;
            """,
        ],
        // Only the pending order was deleted: a trigger without the condition passed.
        "c26-e6": [
            """
            CREATE VIEW v_cart AS
            SELECT order_id, count(*) AS items, sum(quantity * unit_price) AS total
            FROM order_items GROUP BY order_id;

            CREATE FUNCTION tg_v_cart_delete() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN
              DELETE FROM order_items WHERE order_id = OLD.order_id;
              RETURN OLD;
            END $$;

            CREATE TRIGGER remove INSTEAD OF DELETE ON v_cart
            FOR EACH ROW EXECUTE FUNCTION tg_v_cart_delete();

            DELETE FROM v_cart WHERE order_id = 29;
            """,
            """
            CREATE VIEW v_cart AS
            SELECT order_id, count(*) AS items, sum(quantity * unit_price) AS total
            FROM order_items GROUP BY order_id;

            CREATE FUNCTION tg_v_cart_delete() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN
              IF (SELECT status FROM orders WHERE id = OLD.order_id) <> 'pendente' THEN
                RETURN NULL;
              END IF;
              DELETE FROM order_items WHERE order_id = OLD.order_id;
              RETURN OLD;
            END $$;

            CREATE TRIGGER remove INSTEAD OF DELETE ON v_cart
            FOR EACH ROW EXECUTE FUNCTION tg_v_cart_delete();

            DELETE FROM v_cart WHERE order_id = 29;
            """,
        ],
        // Only the policy was checked; the tickets could stay as they were, or all be deleted.
        "c27-e10": [
            """
            ALTER TABLE tickets ADD COLUMN deleted_at timestamptz;
            CREATE POLICY tickets_not_deleted ON tickets AS RESTRICTIVE FOR SELECT TO c27_app
              USING (deleted_at IS NULL);
            """,
            """
            ALTER TABLE tickets ADD COLUMN deleted_at timestamptz;
            CREATE POLICY tickets_not_deleted ON tickets AS RESTRICTIVE FOR SELECT TO c27_app
              USING (deleted_at IS NULL);
            UPDATE tickets SET deleted_at = now();
            """,
        ],
        // All the chapter's sequences had already been used.
        "c29-e14": [
            """
            CREATE SEQUENCE c29.protocols;

            SELECT format('SELECT setval(%L, %s, true);', schemaname || '.' || sequencename, last_value) AS command
            FROM pg_sequences
            WHERE schemaname = 'c29'
            ORDER BY sequencename;
            """,
        ],
        // Without WHERE, the whole store was canceled and the event for 108 came out right.
        "c30-e10": [
            """
            WITH has_changed AS (
              UPDATE orders SET status = 'cancelado'
              RETURNING id, old.status AS previous_status
            )
            INSERT INTO outbox (aggregate, aggregate_id, type, payload, created_at)
            SELECT 'pedido', id, 'pedido.cancelado',
                   jsonb_build_object('order_id', id, 'previous_status', previous_status),
                   '2025-11-03 12:30-03'
            FROM has_changed;
            """,
            """
            WITH has_changed AS (
              UPDATE orders SET status = 'cancelado'
              WHERE id = 108
              RETURNING id, old.status AS previous_status
            )
            INSERT INTO outbox (aggregate, aggregate_id, type, payload, created_at)
            SELECT 'pedido', id, 'pedido.cancelado',
                   jsonb_build_object('order_id', id, 'previous_status', previous_status),
                   now()
            FROM has_changed;
            """,
        ],
        // LIMIT without WITH TIES loses whoever tied.
        "c31-e9": [
            """
            SELECT name, salary FROM employees
            WHERE department = 'Operações' ORDER BY salary LIMIT 1;
            """,
        ],
        // The payment not yet made doesn't count: paid_at IS NOT NULL is part of the ON.
        "c31-e23": [
            """
            SELECT to_char(p.created_at, 'YYYY-MM') AS month, count(DISTINCT p.id) AS orders,
                   coalesce(sum(pg.value), 0) AS paid,
                   string_agg(DISTINCT pg.method, ',' ORDER BY pg.method) AS methods
            FROM orders p
            LEFT JOIN payments pg ON pg.order_id = p.id
            WHERE p.created_at >= '2025-09-01'
            GROUP BY 1
            ORDER BY 1;
            """,
            """
            SELECT to_char(p.created_at, 'YYYY-MM') AS month, count(DISTINCT p.id) AS orders,
                   coalesce(sum(pg.value), 0) AS paid,
                   string_agg(DISTINCT pg.method, ',' ORDER BY pg.method) AS methods
            FROM orders p
            LEFT JOIN payments pg ON pg.order_id = p.id
            WHERE p.created_at >= '2025-09-01' AND pg.paid_at IS NOT NULL
            GROUP BY 1
            ORDER BY 1;
            """,
        ],
        // By revenue there was no tie, and row_number() passed.
        "c32-e13": [
            """
            WITH t AS (
              SELECT d.quarter, d.day_name, count(DISTINCT f.order_id) AS orders
              FROM fact_sales f JOIN dim_date d ON d.date_key = f.date_key
              GROUP BY 1, 2
            ), r AS (
              SELECT quarter, day_name, orders,
                     round(100.0 * orders / sum(orders) OVER (PARTITION BY quarter), 1) AS pct,
                     row_number() OVER (PARTITION BY quarter ORDER BY orders DESC) AS pos
              FROM t
            )
            SELECT quarter, day_name, orders, pct FROM r WHERE pos = 1;
            """,
            """
            WITH t AS (
              SELECT d.quarter, d.day_name, count(*) AS orders
              FROM fact_sales f JOIN dim_date d ON d.date_key = f.date_key
              GROUP BY 1, 2
            ), r AS (
              SELECT quarter, day_name, orders,
                     round(100.0 * orders / sum(orders) OVER (PARTITION BY quarter), 1) AS pct,
                     rank() OVER (PARTITION BY quarter ORDER BY orders DESC) AS pos
              FROM t
            )
            SELECT quarter, day_name, orders, pct FROM r WHERE pos = 1;
            """,
        ],
        // By revenue there was no tie, and row_number() passed.
        "c32-e19": [
            """
            SELECT region, customer_id, orders
            FROM (
              SELECT c.region, c.customer_id, count(DISTINCT f.order_id) AS orders,
                     row_number() OVER (PARTITION BY c.region ORDER BY count(DISTINCT f.order_id) DESC) AS pos
              FROM fact_sales f
              JOIN dim_customer c ON c.customer_key = f.customer_key
              WHERE c.region IS NOT NULL
              GROUP BY c.region, c.customer_id
            ) t
            WHERE pos = 1;
            """,
        ],
        // Only the final state was checked: loading the whole year at once passed.
        "c32-e22": [
            """
            CREATE TABLE agg_category_month (
              year_month text, root_category text, revenue numeric(14,2) NOT NULL,
              PRIMARY KEY (year_month, root_category)
            );
            INSERT INTO agg_category_month
            SELECT d.year_month, p.root_category, sum(f.revenue)
            FROM fact_sales f
            JOIN dim_date d    ON d.date_key = f.date_key
            JOIN dim_product p ON p.product_key = f.product_key
            GROUP BY 1, 2;
            INSERT INTO agg_category_month
            SELECT d.year_month, p.root_category, sum(f.revenue)
            FROM fact_sales f
            JOIN dim_date d    ON d.date_key = f.date_key
            JOIN dim_product p ON p.product_key = f.product_key
            WHERE d.year_month >= (SELECT max(year_month) FROM agg_category_month)
            GROUP BY 1, 2
            ON CONFLICT (year_month, root_category) DO UPDATE SET revenue = EXCLUDED.revenue;
            """,
        ],
    ]
}

extension DatabaseTests {
    /// In Portuguese, every wrong answer; in English, which has the same tests and the same SQL,
    /// the first of each exercise, to prove the grader rejects in both languages.
    @Test(arguments: AppLanguage.allCases) func plausibleWrongAnswersAreRejected(_ lang: AppLanguage) async throws {
        let book = try ExerciseBook.load(from: ResourceLocator.content(lang))
        #expect(Set(book.exercises.map(\.id)) == Set(WrongAnswers.playground.keys), "todo exercício tem respostas erradas, e só eles")
        var accepted: [String] = []
        for ex in book.exercises {
            let wrongs = WrongAnswers.playground[ex.id] ?? []
            for (n, wrong) in (lang == .pt ? wrongs : Array(wrongs.prefix(1))).enumerated() {
                var all = true
                for i in ex.tests.indices where all {
                    // An index created by a wrong answer changes the estimates: fresh copy.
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

    /// What each exercise declares in tools/sql/checks: wrong answers that the extra cases have to
    /// reject and right answers, different from the solution, that they have to accept. In English,
    /// which has the same SQL, only the first of each list.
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

    /// A case that measures the answer says in one sentence what was missing, with the measured
    /// value, and doesn't show the grader's commands or columns.
    @Test(arguments: [
        ("c14-e7", "CREATE INDEX ON events (created_at);", "páginas"),
        ("c15-e10", "SET LOCAL enable_nestloop = off; SET LOCAL enable_mergejoin = off;", "não desligar tipos de join"),
        ("c16-e1", "CREATE INDEX ON sales (channel) WHERE coupon IS NOT NULL;", "quase a tabela inteira"),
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

    /// Every `says` in the guide shows up with the values in place for some rejected answer.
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

    /// SQLSTATE alone accepts any command that runs into the same code, on any table.
    @Test(arguments: AppLanguage.allCases) func errorExercisesSayMoreThanTheCode(_ lang: AppLanguage) throws {
        let guide = try Guide.load(from: ResourceLocator.content(lang))
        let loose = guide.chapters.flatMap(\.exercises)
            .filter { $0.check == .error && $0.expectOn == nil && $0.expectIn.isEmpty && $0.cases.isEmpty }
            .map(\.id)
        #expect(loose.isEmpty, "só conferem o código do erro: \(loose)")
    }

    /// In the guide exercises the grading compares with the solution in a single scenario. The
    /// minimum it has to reject: the editor as it came, an answer that does nothing and, when the
    /// result has rows, the same result without the first one.
    @Test func guideChecksRejectDoingNothing() async throws {
        let guide = try Guide.load(from: ResourceLocator.content(.pt))
        let items = guide.chapters.flatMap { ch in
            ch.exercises.filter { $0.check != .none }.map { (ex: $0, searchPath: Self.searchPath(forChapter: ch.id)) }
        }
        func attempts(_ ex: GuideExercise) -> [String] {
            var out = ["SELECT 1 AS nothing;"]
            let starter = SQLText.stripComments(ex.starter).trimmingCharacters(in: .whitespacesAndNewlines)
            if !starter.isEmpty { out.append(ex.starter) }
            if ex.check == .result {
                let statements = SQLText.split(ex.solution).filter { !SQLText.isTxControl($0.text) }
                if statements.count == 1, let s = statements.first, SQLText.isQueryish(s.text),
                   s.text.range(of: #"^\s*(SELECT|WITH|TABLE|VALUES)\b"#, options: [.regularExpression, .caseInsensitive]) != nil,
                   s.text.range(of: #"\b(INSERT|UPDATE|DELETE|MERGE)\b"#, options: [.regularExpression, .caseInsensitive]) == nil {
                    out.append("SELECT * FROM (\(ScriptRunner.trimSemicolon(s.text))) AS first_without OFFSET 1;")
                }
            }
            return out
        }
        // In sequence, as in guideSolutionsPassTheirChecks: here a deadlock between parallel
        // gradings would count as a rejected answer and hide a loose grading.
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
    /// The examples are the facts the text states: each one runs without errors in the app's
    /// PostgreSQL, except the ones that exist to show an error, and those end in the announced
    /// SQLSTATE. In English the SQL is the same, apart from comments and the odd literal that is
    /// text: only the examples of chapters where an English example differs beyond comments run
    /// again.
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
            // Examples that write change the database for the following ones in the same chapter,
            // as in the app.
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

    /// Internal links in the text ("#c04", "#c04-5") point to chapters and sections that exist.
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
