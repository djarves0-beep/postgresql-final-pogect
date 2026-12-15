-- =====================================================================
-- 03_queries.sql — 10 аналитических запросов
-- =====================================================================

-- 1. Цель: 5 самых дорогих товаров в ценовом диапазоне 1 000–30 000 руб.
--    Конструкции: WHERE, BETWEEN, ORDER BY, LIMIT
SELECT product_id, name AS product_name, price
FROM products
WHERE price BETWEEN 1000 AND 30000
ORDER BY price DESC
LIMIT 5;

-- 2. Цель: уникальные названия товаров Nova из категорий «Смартфоны» и «Аксессуары».
--    Конструкции: ILIKE, IN, DISTINCT
SELECT DISTINCT name AS product_name
FROM products
WHERE name ILIKE '%nova%'
  AND category_id IN (1, 3)
ORDER BY product_name;

-- 3. Цель: показать статус заполнения описания товара.
--    Конструкции: IS NULL, CASE
SELECT product_id,
       name AS product_name,
       CASE WHEN description IS NULL THEN 'описание не заполнено'
            ELSE 'описание заполнено'
       END AS description_status
FROM products
ORDER BY (description IS NULL) DESC, product_id;

-- 4. Цель: заказы с именами клиентов и названиями купленных товаров.
--    Конструкции: INNER JOIN (4 таблицы: customers, orders, order_items, products)
SELECT o.order_id,
       o.order_date,
       c.full_name    AS customer_name,
       p.name         AS product_name,
       oi.quantity,
       oi.quantity * oi.unit_price AS line_total
FROM orders o
JOIN customers   c  ON c.customer_id = o.customer_id
JOIN order_items oi ON oi.order_id   = o.order_id
JOIN products    p  ON p.product_id  = oi.product_id
ORDER BY o.order_id, p.name;

-- 5. Цель: клиенты, у которых нет ни одного заказа.
--    Конструкции: LEFT JOIN + IS NULL
SELECT c.customer_id, c.full_name AS customer_name, c.email
FROM customers c
LEFT JOIN orders o ON o.customer_id = c.customer_id
WHERE o.order_id IS NULL
ORDER BY c.customer_id;

-- 6. Цель: по каждому клиенту — число заказов, сумма и средняя стоимость заказа
--    (отменённые не учитываются). Сумма заказа сначала считается в подзапросе,
--    чтобы JOIN с позициями не привёл к двойному счёту при подсчёте заказов.
--    Конструкции: GROUP BY, COUNT, SUM, AVG
SELECT c.customer_id,
       c.full_name                    AS customer_name,
       COUNT(t.order_id)              AS orders_count,
       SUM(t.order_total)             AS total_spent,
       ROUND(AVG(t.order_total), 2)   AS avg_order_total
FROM customers c
JOIN (
    SELECT o.order_id, o.customer_id,
           SUM(oi.quantity * oi.unit_price) AS order_total
    FROM orders o
    JOIN order_items oi ON oi.order_id = o.order_id
    WHERE o.status <> 'cancelled'
    GROUP BY o.order_id, o.customer_id
) t ON t.customer_id = c.customer_id
GROUP BY c.customer_id, c.full_name
ORDER BY total_spent DESC;

-- 7. Цель: клиенты с двумя и более заказами.
--    Конструкции: GROUP BY, HAVING
SELECT c.customer_id,
       c.full_name     AS customer_name,
       COUNT(*)        AS orders_count
FROM customers c
JOIN orders o ON o.customer_id = c.customer_id
GROUP BY c.customer_id, c.full_name
HAVING COUNT(*) >= 2
ORDER BY orders_count DESC, customer_name;

-- 8. Цель: товары дороже средней цены по магазину.
--    Конструкции: подзапрос
SELECT product_id, name AS product_name, price
FROM products
WHERE price > (SELECT AVG(price) FROM products)
ORDER BY price DESC;

-- 9. Цель: выручка по категориям (без отменённых заказов) и выбор категорий-лидеров,
--    у которых выручка не ниже средней по категориям.
--    Конструкции: CTE (WITH)
WITH category_revenue AS (
    SELECT cat.category_id,
           cat.name AS category_name,
           SUM(oi.quantity * oi.unit_price) AS revenue
    FROM categories cat
    JOIN products    p  ON p.category_id = cat.category_id
    JOIN order_items oi ON oi.product_id = p.product_id
    JOIN orders      o  ON o.order_id    = oi.order_id
    WHERE o.status <> 'cancelled'
    GROUP BY cat.category_id, cat.name
)
SELECT category_name, revenue
FROM category_revenue
WHERE revenue >= (SELECT AVG(revenue) FROM category_revenue)
ORDER BY revenue DESC;

-- 10. Цель: пронумеровать товары по цене (от дорогих к дешёвым) внутри каждой категории.
--     Конструкции: оконная функция ROW_NUMBER() OVER (PARTITION BY ...)
SELECT cat.name AS category_name,
       p.name   AS product_name,
       p.price,
       ROW_NUMBER() OVER (PARTITION BY cat.category_id ORDER BY p.price DESC) AS price_rank
FROM products p
JOIN categories cat ON cat.category_id = p.category_id
ORDER BY cat.name, price_rank;
