-- =====================================================================
-- Online Retail Store - DBMS Project
-- views.sql
--
-- Views wrap up the joins/aggregations that queries.sql and
-- procedures.sql reuse often, so the logic is written once. Run this
-- AFTER insert_data.sql (views don't need data to exist to be
-- *created*, but there's nothing to look at otherwise).
-- =====================================================================

USE online_retail_store;

-- ---------------------------------------------------------------------
-- view_order_details
-- One row per order item, fully joined with customer/product/seller
-- context. This is the base view most reports and CRUD-style lookups
-- (View Orders / Order History / Search) build on top of.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW view_order_details AS
SELECT
    o.order_id,
    o.order_status,
    o.order_purchase_timestamp,
    c.customer_id,
    c.customer_city,
    c.customer_state,
    oi.order_item_id,
    p.product_id,
    p.product_category_name,
    s.seller_id,
    s.seller_city,
    oi.price,
    oi.freight_value,
    (oi.price + oi.freight_value) AS item_total
FROM orders o
JOIN customers c   ON c.customer_id = o.customer_id
JOIN order_items oi ON oi.order_id = o.order_id
JOIN products p    ON p.product_id = oi.product_id
JOIN sellers s     ON s.seller_id = oi.seller_id;

-- ---------------------------------------------------------------------
-- view_customer_order_summary
-- One row per customer: how many orders they've placed and their
-- lifetime spend. Backs the "Customer Purchase History" report.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW view_customer_order_summary AS
SELECT
    c.customer_id,
    c.customer_city,
    c.customer_state,
    COUNT(DISTINCT o.order_id) AS total_orders,
    COALESCE(SUM(oi.price + oi.freight_value), 0) AS lifetime_spend
FROM customers c
LEFT JOIN orders o      ON o.customer_id = c.customer_id
LEFT JOIN order_items oi ON oi.order_id = o.order_id
GROUP BY c.customer_id, c.customer_city, c.customer_state;

-- ---------------------------------------------------------------------
-- view_product_sales_summary
-- One row per product: how many units sold and revenue generated.
-- Backs "Top Selling Products" AND "Low Stock Products" (see
-- README.md for why "low stock" is approximated this way).
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW view_product_sales_summary AS
SELECT
    p.product_id,
    p.product_category_name,
    COUNT(oi.order_id) AS units_sold,
    COALESCE(SUM(oi.price), 0) AS total_revenue
FROM products p
LEFT JOIN order_items oi ON oi.product_id = p.product_id
GROUP BY p.product_id, p.product_category_name;

-- ---------------------------------------------------------------------
-- view_monthly_sales
-- One row per calendar month: order count and revenue.
-- Backs "Monthly Sales Report".
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW view_monthly_sales AS
SELECT
    DATE_FORMAT(o.order_purchase_timestamp, '%Y-%m') AS sales_month,
    COUNT(DISTINCT o.order_id) AS total_orders,
    SUM(oi.price + oi.freight_value) AS revenue
FROM orders o
JOIN order_items oi ON oi.order_id = o.order_id
GROUP BY sales_month;

-- ---------------------------------------------------------------------
-- view_revenue_by_category
-- One row per product category: items sold and revenue.
-- Backs "Revenue by Category".
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW view_revenue_by_category AS
SELECT
    COALESCE(p.product_category_name, '(uncategorized)') AS category,
    COUNT(*) AS items_sold,
    SUM(oi.price) AS revenue
FROM order_items oi
JOIN products p ON p.product_id = oi.product_id
GROUP BY category;

-- ---------------------------------------------------------------------
-- view_payment_method_summary
-- One row per payment type: usage count, total value, avg installments.
-- Backs "Payment Method Analysis".
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW view_payment_method_summary AS
SELECT
    payment_type,
    COUNT(*) AS num_payments,
    SUM(payment_value) AS total_value,
    ROUND(AVG(payment_installments), 2) AS avg_installments
FROM payments
GROUP BY payment_type;
