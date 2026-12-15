-- =====================================================================
-- 05_indexes.sql — индексы и анализ планов
-- ВАЖНО: запускать ТОЛЬКО в тестовой копии (shop_test), не в основной базе!
--   createdb shop_test
--   pg_restore -d shop_test backup.dump
--   psql -d shop_test -a -f 05_indexes.sql
--
-- Выбранные поля:
--   1) orders.customer_id      — FK и фильтр «заказы клиента»; PostgreSQL НЕ создаёт индекс на FK сам.
--   2) order_items.product_id  — соединение с products и отчёты по товарам;
--      UNIQUE (order_id, product_id) начинается с order_id, поэтому поиск по product_id он не ускоряет.
-- =====================================================================

-- Сброс на случай повторного запуска
DROP INDEX IF EXISTS idx_orders_customer_id;
DROP INDEX IF EXISTS idx_order_items_product_id;

-- ---------- Шаг 1. Увеличение объёма данных (>= 10 000 строк) ----------
-- 1.1. Ещё 5000 клиентов
INSERT INTO customers (full_name, email, city)
SELECT 'Клиент ' || g,
       'load_' || g || '@example.com',
       (ARRAY['Москва','Казань','Самара','Тверь'])[1 + g % 4]
FROM generate_series(1, 5000) AS g;

-- 1.2. По 4 заказа на каждого клиента (~20 000 заказов)
INSERT INTO orders (customer_id, order_date, status)
SELECT c.customer_id,
       now() - make_interval(days => (random() * 365)::int),
       (ARRAY['new','paid','shipped','delivered','cancelled'])[1 + floor(random() * 5)::int]
FROM customers c
CROSS JOIN generate_series(1, 4);

-- 1.3. По 2 позиции в каждом новом заказе (исходные заказы 1–22 не трогаем)
INSERT INTO order_items (order_id, product_id, quantity, unit_price)
SELECT o.order_id, p.product_id, 1 + floor(random() * 3)::int, p.price
FROM orders o
JOIN products p ON p.product_id = 1 + (o.order_id % 15)
WHERE o.order_id > 22;

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
SELECT o.order_id, p.product_id, 1 + floor(random() * 3)::int, p.price
FROM orders o
JOIN products p ON p.product_id = 1 + ((o.order_id + 7) % 15)
WHERE o.order_id > 22;

-- Проверка объёма
SELECT 'customers' AS tbl, COUNT(*) FROM customers
UNION ALL SELECT 'orders',      COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items;

-- ---------- Шаг 2. План ДО индексов ----------
ANALYZE;

EXPLAIN (ANALYZE, BUFFERS)
SELECT o.order_id, o.order_date, o.status,
       SUM(oi.quantity * oi.unit_price) AS order_total
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.customer_id = 2500
GROUP BY o.order_id, o.order_date, o.status;

-- ---------- Шаг 3. Создание индексов (B-tree) ----------
CREATE INDEX idx_orders_customer_id     ON orders (customer_id);
CREATE INDEX idx_order_items_product_id ON order_items (product_id);

-- ---------- Шаг 4. План ПОСЛЕ индексов (те же данные) ----------
ANALYZE;

EXPLAIN (ANALYZE, BUFFERS)
SELECT o.order_id, o.order_date, o.status,
       SUM(oi.quantity * oi.unit_price) AS order_total
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
WHERE o.customer_id = 2500
GROUP BY o.order_id, o.order_date, o.status;

-- ---------- Дополнительно: проверка второго индекса ----------
EXPLAIN (ANALYZE, BUFFERS)
SELECT oi.order_id, oi.quantity
FROM order_items oi
WHERE oi.product_id = 7;
-- Здесь доля строк с product_id = 7 около 1/15 (~7 %), поэтому планировщик может выбрать
-- Bitmap Scan или Seq Scan: индекс на столбце с низкой избирательностью даёт малый выигрыш.

-- Желательно: повторите блоки EXPLAIN по 3 раза и сравните медианы Execution Time.
