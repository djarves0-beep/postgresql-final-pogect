-- =====================================================================
-- 04_checks.sql — CRUD, транзакции, проверка ограничений
-- Запускать ПОСЛЕ 02_seed.sql.
-- =====================================================================

-- ---------- Часть 1. INSERT / UPDATE / DELETE внутри транзакции с ROLLBACK ----------
BEGIN;

SELECT 'до изменений' AS moment, COUNT(*) AS customers_count FROM customers;

INSERT INTO customers (full_name, email, city)
VALUES ('Тестов Тест', 'test.rollback@example.com', 'Москва');          -- CREATE

SELECT 'после INSERT' AS moment, customer_id, full_name, city
FROM customers WHERE email = 'test.rollback@example.com';

UPDATE customers SET city = 'Казань'
WHERE email = 'test.rollback@example.com';                              -- UPDATE

SELECT 'после UPDATE' AS moment, customer_id, full_name, city
FROM customers WHERE email = 'test.rollback@example.com';

DELETE FROM customers WHERE email = 'test.rollback@example.com';        -- DELETE

SELECT 'после DELETE (внутри транзакции)' AS moment, COUNT(*) AS customers_count FROM customers;

ROLLBACK;   -- все изменения отменены

SELECT 'после ROLLBACK' AS moment, COUNT(*) AS customers_count FROM customers;


-- ---------- Часть 2. Транзакция с COMMIT ----------
BEGIN;

UPDATE customers SET phone = '+7 900 000-00-09' WHERE customer_id = 9;

SELECT 'внутри транзакции' AS moment, customer_id, phone FROM customers WHERE customer_id = 9;

COMMIT;     -- изменение зафиксировано

SELECT 'после COMMIT' AS moment, customer_id, phone FROM customers WHERE customer_id = 9;

-- COMMIT навсегда сохраняет изменения транзакции и делает их видимыми другим сеансам.
-- ROLLBACK отменяет все изменения с момента BEGIN, база возвращается в прежнее состояние.


-- ---------- Часть 3. Проверка ограничений (команды ОШИБОЧНЫЕ — закомментированы) ----------
-- Раскомментируйте и запускайте по одной в отдельном сеансе; сообщение об ошибке — в evidence.

-- 3.1. Нарушение CHECK (отрицательная цена):
-- INSERT INTO products (category_id, name, price) VALUES (1, 'Тест', -100);
-- ожидается: ERROR: new row for relation "products" violates check constraint "products_price_check"

-- 3.2. Нарушение FOREIGN KEY (несуществующая категория):
-- INSERT INTO products (category_id, name, price) VALUES (999, 'Тест', 100);
-- ожидается: ERROR: insert or update on table "products" violates foreign key constraint "products_category_id_fkey"
