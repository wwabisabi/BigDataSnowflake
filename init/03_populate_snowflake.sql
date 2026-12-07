-- ============================================================
-- BigDataSnowflake | 03_populate_snowflake.sql
-- Заполнение измерений и таблицы фактов из mock_data.
-- PostgreSQL 16
-- Запускать после 01_load.sql и 02_create_snowflake.sql.
-- ============================================================

BEGIN;

-- 1. Страны: собираем все страны из источника.
INSERT INTO dim_country (country_name)
SELECT country_name
FROM (
    SELECT DISTINCT NULLIF(BTRIM(customer_country), '') AS country_name FROM mock_data
    UNION
    SELECT DISTINCT NULLIF(BTRIM(seller_country), '') FROM mock_data
    UNION
    SELECT DISTINCT NULLIF(BTRIM(store_country), '') FROM mock_data
    UNION
    SELECT DISTINCT NULLIF(BTRIM(supplier_country), '') FROM mock_data
) countries
WHERE country_name IS NOT NULL
ON CONFLICT (country_name) DO NOTHING;

-- 2. Города: город определяется вместе со страной.
-- В источнике города есть только у магазинов и поставщиков.
INSERT INTO dim_city (city_name, country_id)
SELECT DISTINCT src.city_name, c.country_id
FROM (
    SELECT NULLIF(BTRIM(store_city), '') AS city_name,
           NULLIF(BTRIM(store_country), '') AS country_name
    FROM mock_data
    UNION
    SELECT NULLIF(BTRIM(supplier_city), ''),
           NULLIF(BTRIM(supplier_country), '')
    FROM mock_data
) src
JOIN dim_country c ON c.country_name = src.country_name
WHERE src.city_name IS NOT NULL
ON CONFLICT (city_name, country_id) DO NOTHING;

-- 3. Бренды.
INSERT INTO dim_brand (brand_name)
SELECT DISTINCT NULLIF(BTRIM(product_brand), '')
FROM mock_data
WHERE NULLIF(BTRIM(product_brand), '') IS NOT NULL
ON CONFLICT (brand_name) DO NOTHING;

-- 4. Категории.
-- Сохраняем пару product_category + pet_category как в согласованной модели.
-- Это техническая комбинация исходных атрибутов, не утверждение об их семантической связи.
INSERT INTO dim_category (product_category, pet_category)
SELECT DISTINCT
       NULLIF(BTRIM(product_category), ''),
       NULLIF(BTRIM(pet_category), '')
FROM mock_data
WHERE NULLIF(BTRIM(product_category), '') IS NOT NULL
  AND NULLIF(BTRIM(pet_category), '') IS NOT NULL
ON CONFLICT (product_category, pet_category) DO NOTHING;

-- 5. Типы питомцев: только customer_pet_type.
-- pet_category сюда не объединяем: это отдельное поле источника.
INSERT INTO dim_pet_type (pet_type_name)
SELECT DISTINCT NULLIF(BTRIM(customer_pet_type), '')
FROM mock_data
WHERE NULLIF(BTRIM(customer_pet_type), '') IS NOT NULL
ON CONFLICT (pet_type_name) DO NOTHING;

-- 6. Магазины.
-- store_name не уникален в источнике, поэтому идентифицируем магазин по store_email.
INSERT INTO dim_store (
    store_name, store_location, city_id, store_state, store_phone, store_email
)
SELECT DISTINCT ON (m.store_email)
       m.store_name,
       m.store_location,
       ci.city_id,
       NULLIF(BTRIM(m.store_state), ''),
       m.store_phone,
       m.store_email
FROM mock_data m
JOIN dim_country co ON co.country_name = m.store_country
JOIN dim_city ci
  ON ci.city_name = m.store_city
 AND ci.country_id = co.country_id
ORDER BY m.store_email
ON CONFLICT (store_email) DO NOTHING;

-- 7. Поставщики.
-- supplier_name также повторяется; ключ источника — supplier_email.
INSERT INTO dim_supplier (
    supplier_name, supplier_contact, supplier_email,
    supplier_phone, supplier_address, city_id
)
SELECT DISTINCT ON (m.supplier_email)
       m.supplier_name,
       m.supplier_contact,
       m.supplier_email,
       m.supplier_phone,
       m.supplier_address,
       ci.city_id
FROM mock_data m
JOIN dim_country co ON co.country_name = m.supplier_country
JOIN dim_city ci
  ON ci.city_name = m.supplier_city
 AND ci.country_id = co.country_id
ORDER BY m.supplier_email
ON CONFLICT (supplier_email) DO NOTHING;

-- 8. Покупатели.
INSERT INTO dim_customer (
    customer_first_name, customer_last_name, customer_email,
    customer_age, country_id, customer_postal_code
)
SELECT DISTINCT ON (m.customer_email)
       m.customer_first_name,
       m.customer_last_name,
       m.customer_email,
       m.customer_age::INT,
       co.country_id,
       NULLIF(BTRIM(m.customer_postal_code), '')
FROM mock_data m
JOIN dim_country co ON co.country_name = m.customer_country
ORDER BY m.customer_email
ON CONFLICT (customer_email) DO NOTHING;

-- 9. Продавцы.
-- Продавец связан с магазином через store_email.
-- Отсутствующие почтовые индексы сохраняются как NULL.
INSERT INTO dim_seller (
    seller_first_name,
    seller_last_name,
    seller_email,
    store_id,
    country_id,
    seller_postal_code
)
SELECT DISTINCT ON (m.seller_email)
       m.seller_first_name,
       m.seller_last_name,
       m.seller_email,
       st.store_id,
       co.country_id,
       NULLIF(BTRIM(m.seller_postal_code), '')
FROM mock_data m
JOIN dim_store st
  ON st.store_email = m.store_email
JOIN dim_country co
  ON co.country_name = BTRIM(m.seller_country)
ORDER BY m.seller_email
ON CONFLICT (seller_email) DO NOTHING;

-- 10. Товары.
-- product_name повторяется (всего несколько значений), поэтому товар
-- сопоставляется по совокупности исходных характеристик.
INSERT INTO dim_product (
    product_name, category_id, brand_id, product_price, supplier_id,
    product_quantity, product_weight, product_color, product_size,
    product_material, product_description, product_rating, product_reviews,
    product_release_date, product_expiry_date
)
SELECT DISTINCT
       m.product_name,
       cat.category_id,
       br.brand_id,
       m.product_price::NUMERIC(10,2),
       sup.supplier_id,
       m.product_quantity::INT,
       m.product_weight::NUMERIC(10,2),
       m.product_color,
       m.product_size,
       m.product_material,
       m.product_description,
       m.product_rating::NUMERIC(3,1),
       m.product_reviews::INT,
       m.product_release_date::DATE,
       m.product_expiry_date::DATE
FROM mock_data m
JOIN dim_category cat
  ON cat.product_category = m.product_category
 AND cat.pet_category = m.pet_category
JOIN dim_brand br ON br.brand_name = m.product_brand
JOIN dim_supplier sup ON sup.supplier_email = m.supplier_email
ON CONFLICT DO NOTHING;

-- 11. Питомцы.
INSERT INTO dim_pet (pet_name, pet_type_id, pet_breed, customer_id)
SELECT DISTINCT
       m.customer_pet_name,
       pt.pet_type_id,
       m.customer_pet_breed,
       cu.customer_id
FROM mock_data m
JOIN dim_pet_type pt ON pt.pet_type_name = m.customer_pet_type
JOIN dim_customer cu ON cu.customer_email = m.customer_email
ON CONFLICT (customer_id, pet_name, pet_type_id, pet_breed) DO NOTHING;

-- 12. Продажи.
-- Для товара используем все его характеристики, а не product_name.
-- source_file + id сохраняют ссылку на конкретную исходную строку.
INSERT INTO fact_sales (
    sale_date, customer_id, seller_id, product_id, store_id,
    quantity, total_price, source_file, source_record_id
)
SELECT
    m.sale_date::DATE,
    cu.customer_id,
    se.seller_id,
    pr.product_id,
    st.store_id,
    m.sale_quantity::INT,
    m.sale_total_price::NUMERIC(12,2),
    m.source_file,
    m.id::INT
FROM mock_data m
JOIN dim_customer cu ON cu.customer_email = m.customer_email
JOIN dim_seller se ON se.seller_email = m.seller_email
JOIN dim_store st ON st.store_email = m.store_email
JOIN dim_category cat
  ON cat.product_category = m.product_category
 AND cat.pet_category = m.pet_category
JOIN dim_brand br ON br.brand_name = m.product_brand
JOIN dim_supplier sup ON sup.supplier_email = m.supplier_email
JOIN dim_product pr
  ON pr.product_name = m.product_name
 AND pr.category_id = cat.category_id
 AND pr.brand_id = br.brand_id
 AND pr.product_price = m.product_price::NUMERIC(10,2)
 AND pr.supplier_id = sup.supplier_id
 AND pr.product_quantity = m.product_quantity::INT
 AND pr.product_weight = m.product_weight::NUMERIC(10,2)
 AND pr.product_color = m.product_color
 AND pr.product_size = m.product_size
 AND pr.product_material = m.product_material
 AND pr.product_description = m.product_description
 AND pr.product_rating = m.product_rating::NUMERIC(3,1)
 AND pr.product_reviews = m.product_reviews::INT
 AND pr.product_release_date = m.product_release_date::DATE
 AND pr.product_expiry_date = m.product_expiry_date::DATE
ON CONFLICT (source_file, source_record_id) DO NOTHING;

COMMIT;

-- Контрольные результаты после заполнения.
SELECT 'dim_country' AS table_name, COUNT(*) AS row_count FROM dim_country
UNION ALL SELECT 'dim_city', COUNT(*) FROM dim_city
UNION ALL SELECT 'dim_brand', COUNT(*) FROM dim_brand
UNION ALL SELECT 'dim_category', COUNT(*) FROM dim_category
UNION ALL SELECT 'dim_pet_type', COUNT(*) FROM dim_pet_type
UNION ALL SELECT 'dim_store', COUNT(*) FROM dim_store
UNION ALL SELECT 'dim_supplier', COUNT(*) FROM dim_supplier
UNION ALL SELECT 'dim_customer', COUNT(*) FROM dim_customer
UNION ALL SELECT 'dim_seller', COUNT(*) FROM dim_seller
UNION ALL SELECT 'dim_product', COUNT(*) FROM dim_product
UNION ALL SELECT 'dim_pet', COUNT(*) FROM dim_pet
UNION ALL SELECT 'fact_sales', COUNT(*) FROM fact_sales
ORDER BY table_name;
