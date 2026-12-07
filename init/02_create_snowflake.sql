-- ============================================================
-- BigDataSnowflake
-- Создание физической модели «Снежинка»
-- PostgreSQL 16
--
-- Модель: 1 таблица фактов + 11 таблиц измерений.
-- Сначала создаются справочники верхнего уровня, затем зависимые
-- измерения и в конце таблица фактов.
-- ============================================================

-- -------------------------
-- 1. Географические измерения
-- -------------------------

CREATE TABLE IF NOT EXISTS dim_country (
    country_id   SERIAL PRIMARY KEY,
    country_name VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS dim_city (
    city_id    SERIAL PRIMARY KEY,
    city_name  VARCHAR(100) NOT NULL,
    country_id INT NOT NULL REFERENCES dim_country(country_id),
    CONSTRAINT uq_dim_city_name_country UNIQUE (city_name, country_id)
);

-- -------------------------
-- 2. Независимые справочники
-- -------------------------

CREATE TABLE IF NOT EXISTS dim_brand (
    brand_id   SERIAL PRIMARY KEY,
    brand_name VARCHAR(100) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS dim_category (
    category_id      SERIAL PRIMARY KEY,
    product_category VARCHAR(100) NOT NULL,
    pet_category     VARCHAR(100) NOT NULL,
    CONSTRAINT uq_dim_category_pair
        UNIQUE (product_category, pet_category)
);

CREATE TABLE IF NOT EXISTS dim_pet_type (
    pet_type_id   SERIAL PRIMARY KEY,
    pet_type_name VARCHAR(50) NOT NULL UNIQUE
);

-- -------------------------
-- 3. Измерения организаций и людей
-- -------------------------

CREATE TABLE IF NOT EXISTS dim_store (
    store_id       SERIAL PRIMARY KEY,
    store_name     VARCHAR(255) NOT NULL,
    store_location VARCHAR(100) NOT NULL,
    city_id        INT NOT NULL REFERENCES dim_city(city_id),
    store_state    VARCHAR(50),
    store_phone    VARCHAR(50) NOT NULL,
    store_email    VARCHAR(255) NOT NULL UNIQUE
);

CREATE TABLE IF NOT EXISTS dim_supplier (
    supplier_id      SERIAL PRIMARY KEY,
    supplier_name    VARCHAR(255) NOT NULL,
    supplier_contact VARCHAR(255) NOT NULL,
    supplier_email   VARCHAR(255) NOT NULL UNIQUE,
    supplier_phone   VARCHAR(50) NOT NULL,
    supplier_address VARCHAR(255) NOT NULL,
    city_id           INT NOT NULL REFERENCES dim_city(city_id)
);

CREATE TABLE IF NOT EXISTS dim_customer (
    customer_id          SERIAL PRIMARY KEY,
    customer_first_name  VARCHAR(100) NOT NULL,
    customer_last_name   VARCHAR(100) NOT NULL,
    customer_email       VARCHAR(255) NOT NULL UNIQUE,
    customer_age         INT NOT NULL,
    country_id           INT NOT NULL REFERENCES dim_country(country_id),
    customer_postal_code VARCHAR(50)
);

CREATE TABLE IF NOT EXISTS dim_seller (
    seller_id          SERIAL PRIMARY KEY,
    seller_first_name  VARCHAR(100) NOT NULL,
    seller_last_name   VARCHAR(100) NOT NULL,
    seller_email       VARCHAR(255) NOT NULL UNIQUE,
    store_id           INT NOT NULL REFERENCES dim_store(store_id),
    country_id         INT NOT NULL REFERENCES dim_country(country_id),
    seller_postal_code VARCHAR(50)
);

-- -------------------------
-- 4. Измерения товара и питомца
-- -------------------------

CREATE TABLE IF NOT EXISTS dim_product (
    product_id           SERIAL PRIMARY KEY,
    product_name         VARCHAR(255) NOT NULL,
    category_id          INT NOT NULL REFERENCES dim_category(category_id),
    brand_id             INT NOT NULL REFERENCES dim_brand(brand_id),
    product_price        NUMERIC(10,2) NOT NULL,
    supplier_id          INT NOT NULL REFERENCES dim_supplier(supplier_id),
    product_quantity     INT NOT NULL,
    product_weight       NUMERIC(10,2) NOT NULL,
    product_color        VARCHAR(50) NOT NULL,
    product_size         VARCHAR(50) NOT NULL,
    product_material     VARCHAR(100) NOT NULL,
    product_description  TEXT NOT NULL,
    product_rating       NUMERIC(3,1) NOT NULL,
    product_reviews      INT NOT NULL,
    product_release_date DATE NOT NULL,
    product_expiry_date  DATE NOT NULL,

    -- Название товара в источнике повторяется.
    -- Уникальность товара определяется совокупностью его характеристик.
    CONSTRAINT uq_dim_product_identity UNIQUE (
        product_name,
        category_id,
        brand_id,
        product_price,
        supplier_id,
        product_quantity,
        product_weight,
        product_color,
        product_size,
        product_material,
        product_description,
        product_rating,
        product_reviews,
        product_release_date,
        product_expiry_date
    )
);

CREATE TABLE IF NOT EXISTS dim_pet (
    pet_id      SERIAL PRIMARY KEY,
    pet_name    VARCHAR(100) NOT NULL,
    pet_type_id INT NOT NULL REFERENCES dim_pet_type(pet_type_id),
    pet_breed   VARCHAR(100) NOT NULL,
    customer_id INT NOT NULL REFERENCES dim_customer(customer_id),
    CONSTRAINT uq_dim_pet_identity
        UNIQUE (customer_id, pet_name, pet_type_id, pet_breed)
);

-- -------------------------
-- 5. Таблица фактов
-- -------------------------

CREATE TABLE IF NOT EXISTS fact_sales (
    sale_id          SERIAL PRIMARY KEY,
    sale_date        DATE NOT NULL,
    customer_id      INT NOT NULL REFERENCES dim_customer(customer_id),
    seller_id        INT NOT NULL REFERENCES dim_seller(seller_id),
    product_id       INT NOT NULL REFERENCES dim_product(product_id),
    store_id         INT NOT NULL REFERENCES dim_store(store_id),
    quantity         INT NOT NULL,
    total_price      NUMERIC(12,2) NOT NULL,

    -- Техническая ссылка на исходную строку:
    -- source_file + source_record_id однозначно идентифицируют
    -- запись, поскольку id повторяется между разными CSV-файлами.
    source_file      VARCHAR(255) NOT NULL,
    source_record_id INT NOT NULL,

    CONSTRAINT uq_fact_sales_source_record
        UNIQUE (source_file, source_record_id)
);

-- Индексы на внешние ключи для ускорения JOIN и аналитических запросов.
CREATE INDEX IF NOT EXISTS idx_dim_city_country
    ON dim_city(country_id);

CREATE INDEX IF NOT EXISTS idx_dim_store_city
    ON dim_store(city_id);

CREATE INDEX IF NOT EXISTS idx_dim_supplier_city
    ON dim_supplier(city_id);

CREATE INDEX IF NOT EXISTS idx_dim_customer_country
    ON dim_customer(country_id);

CREATE INDEX IF NOT EXISTS idx_dim_seller_store
    ON dim_seller(store_id);

CREATE INDEX IF NOT EXISTS idx_dim_seller_country
    ON dim_seller(country_id);

CREATE INDEX IF NOT EXISTS idx_dim_product_category
    ON dim_product(category_id);

CREATE INDEX IF NOT EXISTS idx_dim_product_brand
    ON dim_product(brand_id);

CREATE INDEX IF NOT EXISTS idx_dim_product_supplier
    ON dim_product(supplier_id);

CREATE INDEX IF NOT EXISTS idx_dim_pet_customer
    ON dim_pet(customer_id);

CREATE INDEX IF NOT EXISTS idx_dim_pet_type
    ON dim_pet(pet_type_id);

CREATE INDEX IF NOT EXISTS idx_fact_sales_date
    ON fact_sales(sale_date);

CREATE INDEX IF NOT EXISTS idx_fact_sales_customer
    ON fact_sales(customer_id);

CREATE INDEX IF NOT EXISTS idx_fact_sales_seller
    ON fact_sales(seller_id);

CREATE INDEX IF NOT EXISTS idx_fact_sales_product
    ON fact_sales(product_id);

CREATE INDEX IF NOT EXISTS idx_fact_sales_store
    ON fact_sales(store_id);
