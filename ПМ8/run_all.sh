#!/usr/bin/env bash
# Полный прогон проекта и сбор доказательств в evidence/.
# Подключение берётся из стандартных переменных окружения (НЕ храните пароль в репозитории):
#   export PGHOST=localhost PGUSER=postgres PGPASSWORD=...
set -u
cd "$(dirname "$0")"
mkdir -p evidence

dropdb --if-exists shop_db; dropdb --if-exists shop_restore; dropdb --if-exists shop_test

createdb shop_db
psql -v ON_ERROR_STOP=1 -d shop_db -f 01_schema.sql -f 02_seed.sql > evidence/01_02_schema_seed_output.txt 2>&1 || { echo "Ошибка в schema/seed"; exit 1; }

psql -d shop_db -a -f 03_queries.sql > evidence/03_queries_output.txt 2>&1
psql -d shop_db -a -f 04_checks.sql  > evidence/04_checks_output.txt  2>&1

# Ожидаемые ошибки ограничений — отдельно
psql -d shop_db -a > evidence/04_constraint_errors.txt 2>&1 <<'SQL'
INSERT INTO products (category_id, name, price) VALUES (1, 'Тест', -100);
INSERT INTO products (category_id, name, price) VALUES (999, 'Тест', 100);
SQL

# Резервная копия и восстановление
pg_dump -Fc shop_db -f backup.dump
createdb shop_restore
pg_restore -d shop_restore backup.dump
for db in shop_db shop_restore; do
  echo "== $db ==" 
  psql -d "$db" -c "SELECT 'categories' t, count(*) FROM categories UNION ALL SELECT 'customers', count(*) FROM customers UNION ALL SELECT 'products', count(*) FROM products UNION ALL SELECT 'orders', count(*) FROM orders UNION ALL SELECT 'order_items', count(*) FROM order_items;"
done > evidence/06_restore_check.txt 2>&1

# Эксперимент с индексами — в тестовой копии
createdb shop_test
pg_restore -d shop_test backup.dump
psql -d shop_test -a -f 05_indexes.sql > evidence/05_indexes_plans.txt 2>&1

echo "Готово. Проверьте файлы в evidence/ и наличие backup.dump"
