
    
  
-- ============================================================
-- BigDataSnowflake | 04_views.sql
-- Аналитические представления для модели «Снежинка».
-- PostgreSQL 16
-- Запускать после 01_load.sql, 02_create_snowflake.sql
-- и 03_populate_snowflake.sql.
-- ============================================================

-- 1. Сводка по количеству записей во всех таблицах модели.
CREATE OR REPLACE VIEW view_schema_summary AS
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
UNION ALL SELECT 'fact_sales', COUNT(*) FROM fact_sales;

-- 2. Выручка по странам.
-- Страна магазина определяется через цепочку:
-- fact_sales -> dim_store -> dim_city -> dim_country.
CREATE OR REPLACE VIEW view_revenue_by_country AS
SELECT
    co.country_name,
    COUNT(fs.sale_id) AS sales_count,
    SUM(fs.quantity) AS units_sold,
    SUM(fs.total_price) AS total_revenue
FROM fact_sales fs
JOIN dim_store st
    ON st.store_id = fs.store_id
JOIN dim_city ci
    ON ci.city_id = st.city_id
JOIN dim_country co
    ON co.country_id = ci.country_id
GROUP BY co.country_id, co.country_name;

-- 3. Топ брендов по выручке.
CREATE OR REPLACE VIEW view_top_brands AS
SELECT
    br.brand_id,
    br.brand_name,
    COUNT(fs.sale_id) AS sales_count,
    SUM(fs.quantity) AS units_sold,
    SUM(fs.total_price) AS total_revenue
FROM fact_sales fs
JOIN dim_product pr
    ON pr.product_id = fs.product_id
JOIN dim_brand br
    ON br.brand_id = pr.brand_id
GROUP BY br.brand_id, br.brand_name;

-- Контроль: представления должны создаться и возвращать данные.
SELECT * FROM view_schema_summary ORDER BY table_name;
SELECT * FROM view_revenue_by_country ORDER BY total_revenue DESC;
SELECT * FROM view_top_brands ORDER BY total_revenue DESC;

