-- =====================================================================
-- Online Retail Store - DBMS Project
-- indexes.sql
--
-- Run this AFTER database.sql (and ideally before insert_data.sql -
-- MySQL maintains indexes incrementally as rows are inserted, but on
-- a table this small it makes no practical difference either way).
--
-- Primary keys and foreign keys are already auto-indexed by InnoDB.
-- The indexes below are added ON TOP of that, deliberately, because
-- the reports in queries.sql filter/sort/group on these exact columns
-- - see README.md -> "Indexing in DBMS" for the reasoning behind each one.
-- =====================================================================

USE online_retail_store;

-- Speeds up: WHERE order_status = ... (e.g. finding cancellable orders)
CREATE INDEX idx_orders_status ON orders (order_status);

-- Speeds up: the Monthly Sales Report's GROUP BY on purchase month
CREATE INDEX idx_orders_purchase_date ON orders (order_purchase_timestamp);

-- Speeds up: Revenue by Category and Search Product (LIKE / GROUP BY on category)
CREATE INDEX idx_products_category ON products (product_category_name);

-- Speeds up: Payment Method Analysis's GROUP BY payment_type
CREATE INDEX idx_payments_type ON payments (payment_type);

-- Speeds up: filtering/reporting on review score buckets
CREATE INDEX idx_reviews_score ON reviews (review_score);

-- Speeds up: looking up the full history of status changes for one order
CREATE INDEX idx_status_log_order ON order_status_log (order_id);
