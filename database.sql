-- =====================================================================
-- Online Retail Store - DBMS Project
-- database.sql
--
-- Creates the database and the full relational schema (tables, PKs,
-- FKs, CHECK constraints only). Indexes live in indexes.sql, sample
-- data loading lives in insert_data.sql, and all the higher-level
-- objects (views/procedures/triggers) live in their own files, so run
-- these scripts in this order:
--
--   1. database.sql      (this file - schema)
--   2. indexes.sql        (extra indexes for the reports in queries.sql)
--   3. insert_data.sql    (loads the 7 CSVs in /dataset)
--   4. views.sql
--   5. procedures.sql
--   6. triggers.sql
--   7. queries.sql        (run these ad-hoc, whenever you like)
--
-- Dataset: Olist Brazilian E-Commerce Public Dataset (real data,
-- sub-sampled to ~2,000 customers). Every column below matches a
-- column that actually exists in the CSVs under /dataset - nothing
-- here was invented (see README.md's "Dataset Notes" section).
--
-- Storage Engine: InnoDB everywhere, deliberately - it's the only
-- common MySQL engine with transactions and foreign keys, both of
-- which this project relies on (see README.md -> ACID Properties).
-- =====================================================================

DROP DATABASE IF EXISTS online_retail_store;
CREATE DATABASE online_retail_store
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE online_retail_store;

-- ---------------------------------------------------------------------
-- 1. CUSTOMERS  (strong entity)
-- ---------------------------------------------------------------------
CREATE TABLE customers (
    customer_id               CHAR(32)     NOT NULL,
    customer_unique_id        CHAR(32)     NOT NULL,
    customer_zip_code_prefix  VARCHAR(10)  NOT NULL,
    customer_city             VARCHAR(100) NOT NULL,
    customer_state            CHAR(2)      NOT NULL,
    PRIMARY KEY (customer_id)
) ENGINE = InnoDB;

-- ---------------------------------------------------------------------
-- 2. SELLERS  (strong entity)
-- ---------------------------------------------------------------------
CREATE TABLE sellers (
    seller_id               CHAR(32)     NOT NULL,
    seller_zip_code_prefix  VARCHAR(10)  NOT NULL,
    seller_city             VARCHAR(100) NOT NULL,
    seller_state            CHAR(2)      NOT NULL,
    PRIMARY KEY (seller_id)
) ENGINE = InnoDB;

-- ---------------------------------------------------------------------
-- 3. PRODUCTS  (strong entity)
-- ---------------------------------------------------------------------
CREATE TABLE products (
    product_id                  CHAR(32)     NOT NULL,
    product_category_name       VARCHAR(100)     NULL,
    product_name_lenght         INT              NULL,
    product_description_lenght  INT              NULL,
    product_photos_qty          INT              NULL,
    product_weight_g            INT              NULL,
    product_length_cm           INT              NULL,
    product_height_cm           INT              NULL,
    product_width_cm            INT              NULL,
    PRIMARY KEY (product_id)
) ENGINE = InnoDB;

-- ---------------------------------------------------------------------
-- 4. ORDERS  (existence depends on a Customer)
--    Relationship: Customer (1) ----< (M) Orders
-- ---------------------------------------------------------------------
CREATE TABLE orders (
    order_id                       CHAR(32)    NOT NULL,
    customer_id                    CHAR(32)    NOT NULL,
    order_status                   VARCHAR(20) NOT NULL DEFAULT 'processing',
    order_purchase_timestamp       DATETIME    NOT NULL,
    order_approved_at              DATETIME        NULL,
    order_delivered_carrier_date   DATETIME        NULL,
    order_delivered_customer_date  DATETIME        NULL,
    order_estimated_delivery_date  DATETIME        NULL,
    PRIMARY KEY (order_id),
    CONSTRAINT fk_orders_customer
        FOREIGN KEY (customer_id) REFERENCES customers (customer_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE = InnoDB;

-- ---------------------------------------------------------------------
-- 5. ORDER_ITEMS  (associative entity resolving the M:N relationship
--    "an Order contains many Products, sold by a Seller")
-- ---------------------------------------------------------------------
CREATE TABLE order_items (
    order_id             CHAR(32)      NOT NULL,
    order_item_id        INT           NOT NULL,
    product_id           CHAR(32)      NOT NULL,
    seller_id            CHAR(32)      NOT NULL,
    shipping_limit_date  DATETIME      NOT NULL,
    price                DECIMAL(10,2) NOT NULL,
    freight_value        DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (order_id, order_item_id),
    CONSTRAINT fk_items_order
        FOREIGN KEY (order_id) REFERENCES orders (order_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_items_product
        FOREIGN KEY (product_id) REFERENCES products (product_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_items_seller
        FOREIGN KEY (seller_id) REFERENCES sellers (seller_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT chk_items_price_nonneg CHECK (price >= 0 AND freight_value >= 0)
) ENGINE = InnoDB;

-- ---------------------------------------------------------------------
-- 6. PAYMENTS  (weak entity - identified by order_id + payment_sequential,
--    because one order can be paid across more than one installment/voucher)
-- ---------------------------------------------------------------------
CREATE TABLE payments (
    order_id              CHAR(32)      NOT NULL,
    payment_sequential    INT           NOT NULL,
    payment_type          VARCHAR(20)   NOT NULL,
    payment_installments  INT           NOT NULL DEFAULT 1,
    payment_value         DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (order_id, payment_sequential),
    CONSTRAINT fk_payments_order
        FOREIGN KEY (order_id) REFERENCES orders (order_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE = InnoDB;

-- ---------------------------------------------------------------------
-- 7. REVIEWS  (weak entity, existence depends on an Order)
-- ---------------------------------------------------------------------
CREATE TABLE reviews (
    review_id                CHAR(32)    NOT NULL,
    order_id                 CHAR(32)    NOT NULL,
    review_score             TINYINT     NOT NULL,
    review_comment_title     VARCHAR(255)    NULL,
    review_comment_message   TEXT            NULL,
    review_creation_date     DATETIME    NOT NULL,
    review_answer_timestamp  DATETIME    NOT NULL,
    PRIMARY KEY (review_id),
    CONSTRAINT fk_reviews_order
        FOREIGN KEY (order_id) REFERENCES orders (order_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT chk_review_score CHECK (review_score BETWEEN 1 AND 5)
) ENGINE = InnoDB;

-- ---------------------------------------------------------------------
-- 8. ORDER_STATUS_LOG  (supporting audit table used by triggers.sql)
--    Not part of the core ER diagram - it exists purely so that
--    trg_orders_status_audit (see triggers.sql) has somewhere to
--    record every status change, demonstrating trigger-based auditing.
-- ---------------------------------------------------------------------
CREATE TABLE order_status_log (
    log_id       INT AUTO_INCREMENT,
    order_id     CHAR(32)    NOT NULL,
    old_status   VARCHAR(20)     NULL,
    new_status   VARCHAR(20) NOT NULL,
    changed_at   DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (log_id),
    CONSTRAINT fk_log_order
        FOREIGN KEY (order_id) REFERENCES orders (order_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE = InnoDB;
