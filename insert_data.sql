-- =====================================================================
-- Online Retail Store - DBMS Project
-- insert_data.sql
--
-- Bulk-loads all 7 CSVs from /dataset directly into MySQL using
-- LOAD DATA LOCAL INFILE. Run this AFTER database.sql and indexes.sql.
--
-- IMPORTANT - run mysql from the project's ROOT folder (the one that
-- contains this file and the dataset/ folder next to it), e.g.:
--
--   cd Online-Retail-Store-DBMS
--   mysql --local-infile=1 -u root -p < insert_data.sql
--
-- The paths below ('dataset/customers.csv', etc.) are resolved on the
-- CLIENT machine relative to your current directory, because LOCAL
-- INFILE reads the file from wherever you're running the mysql client,
-- not from the MySQL server's filesystem.
--
-- If you get "ERROR 3948: Loading local data is disabled", either:
--   (a) add --local-infile=1 to the mysql command above, AND
--   (b) run  SET GLOBAL local_infile = 1;  once on the server (as root), OR
--   (c) add  local-infile=1  under [mysqld] in your my.cnf and restart MySQL.
--
-- Order matters here because of foreign-key dependencies:
--   customers, sellers, products  -->  orders  -->  order_items, payments, reviews
-- =====================================================================

USE online_retail_store;

SET FOREIGN_KEY_CHECKS = 0;

-- ---------------------------------------------------------------------
-- customers.csv  (no blank fields in this table)
-- ---------------------------------------------------------------------
LOAD DATA LOCAL INFILE 'dataset/customers.csv'
INTO TABLE customers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(customer_id, customer_unique_id, customer_zip_code_prefix, customer_city, customer_state);

-- ---------------------------------------------------------------------
-- sellers.csv  (no blank fields in this table)
-- ---------------------------------------------------------------------
LOAD DATA LOCAL INFILE 'dataset/sellers.csv'
INTO TABLE sellers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(seller_id, seller_zip_code_prefix, seller_city, seller_state);

-- ---------------------------------------------------------------------
-- products.csv  (category / dimension columns can be blank for a
-- small number of products - NULLIF turns '' into a real SQL NULL)
-- ---------------------------------------------------------------------
LOAD DATA LOCAL INFILE 'dataset/products.csv'
INTO TABLE products
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(product_id, @category, @name_len, @desc_len, @photos_qty, @weight_g, @length_cm, @height_cm, @width_cm)
SET
    product_category_name      = NULLIF(@category, ''),
    product_name_lenght         = NULLIF(@name_len, ''),
    product_description_lenght  = NULLIF(@desc_len, ''),
    product_photos_qty          = NULLIF(@photos_qty, ''),
    product_weight_g            = NULLIF(@weight_g, ''),
    product_length_cm           = NULLIF(@length_cm, ''),
    product_height_cm           = NULLIF(@height_cm, ''),
    product_width_cm             = NULLIF(@width_cm, '');

-- ---------------------------------------------------------------------
-- orders.csv  (approval/delivery date columns can be blank for
-- orders that were canceled/unavailable before reaching that stage)
-- ---------------------------------------------------------------------
LOAD DATA LOCAL INFILE 'dataset/orders.csv'
INTO TABLE orders
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(order_id, customer_id, order_status, order_purchase_timestamp,
 @approved_at, @delivered_carrier, @delivered_customer, order_estimated_delivery_date)
SET
    order_approved_at              = NULLIF(@approved_at, ''),
    order_delivered_carrier_date   = NULLIF(@delivered_carrier, ''),
    order_delivered_customer_date  = NULLIF(@delivered_customer, '');

-- ---------------------------------------------------------------------
-- order_items.csv  (no blank fields in this table)
-- ---------------------------------------------------------------------
LOAD DATA LOCAL INFILE 'dataset/order_items.csv'
INTO TABLE order_items
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(order_id, order_item_id, product_id, seller_id, shipping_limit_date, price, freight_value);

-- ---------------------------------------------------------------------
-- payments.csv  (no blank fields in this table)
-- ---------------------------------------------------------------------
LOAD DATA LOCAL INFILE 'dataset/payments.csv'
INTO TABLE payments
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(order_id, payment_sequential, payment_type, payment_installments, payment_value);

-- ---------------------------------------------------------------------
-- reviews.csv  (title/message are very often blank - customers rarely
-- write comments; NULLIF preserves that instead of storing empty strings)
-- ---------------------------------------------------------------------
LOAD DATA LOCAL INFILE 'dataset/reviews.csv'
INTO TABLE reviews
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(review_id, order_id, review_score, @title, @message, review_creation_date, review_answer_timestamp)
SET
    review_comment_title    = NULLIF(@title, ''),
    review_comment_message  = NULLIF(@message, '');

SET FOREIGN_KEY_CHECKS = 1;

-- ---------------------------------------------------------------------
-- Sanity check - row counts per table after loading
-- ---------------------------------------------------------------------
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL SELECT 'sellers', COUNT(*) FROM sellers
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items
UNION ALL SELECT 'payments', COUNT(*) FROM payments
UNION ALL SELECT 'reviews', COUNT(*) FROM reviews;
