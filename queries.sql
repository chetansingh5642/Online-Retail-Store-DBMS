-- =====================================================================
-- Online Retail Store - DBMS Project
-- queries.sql
--
-- Ad-hoc SELECT queries you can run any time after the database is
-- set up - these are NOT part of the one-time setup sequence. This
-- file is organized the same way the original menu spec was:
-- View operations first, then the six Sales & Reports.
--
-- Wherever a query needs a specific ID (a customer_id, a keyword,
-- etc.), it's set with a SET @variable = '...'; statement right above
-- the query - just edit that line to look up a different record.
-- =====================================================================

USE online_retail_store;

-- ---------------------------------------------------------------------
-- VIEW CUSTOMERS  (paginate manually with LIMIT/OFFSET)
-- ---------------------------------------------------------------------
SELECT customer_id, customer_unique_id, customer_zip_code_prefix, customer_city, customer_state
FROM customers
ORDER BY customer_city
LIMIT 20 OFFSET 0;

-- ---------------------------------------------------------------------
-- VIEW PRODUCTS
-- ---------------------------------------------------------------------
SELECT product_id, product_category_name, product_weight_g, product_length_cm, product_height_cm, product_width_cm
FROM products
ORDER BY product_category_name
LIMIT 20 OFFSET 0;

-- ---------------------------------------------------------------------
-- VIEW ORDERS
-- ---------------------------------------------------------------------
SELECT order_id, customer_id, order_status, order_purchase_timestamp
FROM orders
ORDER BY order_purchase_timestamp DESC
LIMIT 20 OFFSET 0;

-- ---------------------------------------------------------------------
-- SEARCH PRODUCT BY CATEGORY KEYWORD
-- (edit @keyword, or just CALL sp_search_product('keyword') instead)
-- ---------------------------------------------------------------------
SET @keyword = 'beleza';
SELECT product_id, product_category_name, product_weight_g
FROM products
WHERE product_category_name LIKE CONCAT('%', @keyword, '%');

-- =====================================================================
-- SALES & REPORTS
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. TOP SELLING PRODUCTS
-- ---------------------------------------------------------------------
SELECT product_id, product_category_name, units_sold, total_revenue
FROM view_product_sales_summary
ORDER BY units_sold DESC
LIMIT 10;

-- ---------------------------------------------------------------------
-- 2. MONTHLY SALES REPORT
-- ---------------------------------------------------------------------
SELECT sales_month, total_orders, revenue
FROM view_monthly_sales
ORDER BY sales_month;

-- ---------------------------------------------------------------------
-- 3. REVENUE BY CATEGORY
-- ---------------------------------------------------------------------
SELECT category, items_sold, revenue
FROM view_revenue_by_category
ORDER BY revenue DESC;

-- ---------------------------------------------------------------------
-- 4. CUSTOMER PURCHASE HISTORY
-- (edit @customer_id, or CALL sp_order_history('...') for the itemized version)
-- ---------------------------------------------------------------------
SET @customer_id = (SELECT customer_id FROM customers LIMIT 1);
SELECT customer_id, total_orders, lifetime_spend
FROM view_customer_order_summary
WHERE customer_id = @customer_id;

-- ---------------------------------------------------------------------
-- 5. LOW STOCK PRODUCTS
-- Note: this dataset does not track live inventory counts, so "low
-- stock" is approximated as the LEAST-ordered products (low demand) -
-- the closest real signal the data actually provides for "needs
-- restocking". See README.md's Dataset Notes for the full reasoning.
-- ---------------------------------------------------------------------
SELECT product_id, product_category_name, units_sold
FROM view_product_sales_summary
ORDER BY units_sold ASC
LIMIT 10;

-- ---------------------------------------------------------------------
-- 6. PAYMENT METHOD ANALYSIS
-- ---------------------------------------------------------------------
SELECT payment_type, num_payments, total_value, avg_installments
FROM view_payment_method_summary
ORDER BY total_value DESC;

-- ---------------------------------------------------------------------
-- BONUS: order status change history (demonstrates triggers.sql's
-- trg_orders_status_audit in action)
-- ---------------------------------------------------------------------
SELECT order_id, old_status, new_status, changed_at
FROM order_status_log
ORDER BY changed_at DESC
LIMIT 20;
