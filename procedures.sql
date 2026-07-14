-- =====================================================================
-- Online Retail Store - DBMS Project
-- procedures.sql
--
-- Stored procedures are this project's replacement for a menu-driven
-- application layer: every "Add/Update/Delete/Place Order/Cancel
-- Order" action from the original spec is now a CALL statement you
-- run directly in the MySQL client. Run this AFTER views.sql.
--
-- sp_place_order is the centerpiece for ACID / Atomicity (see
-- README.md -> "ACID Properties and Transactions"): the order header,
-- every item, and the payment are inserted as ONE transaction. If
-- anything fails partway through, the whole thing rolls back.
-- =====================================================================

USE online_retail_store;

DELIMITER $$

-- =====================================================================
-- CUSTOMER MANAGEMENT
-- =====================================================================
DROP PROCEDURE IF EXISTS sp_add_customer $$
CREATE PROCEDURE sp_add_customer (
    IN p_customer_id        CHAR(32),
    IN p_customer_unique_id CHAR(32),
    IN p_zip_code_prefix    VARCHAR(10),
    IN p_city               VARCHAR(100),
    IN p_state              CHAR(2)
)
BEGIN
    INSERT INTO customers (customer_id, customer_unique_id, customer_zip_code_prefix, customer_city, customer_state)
    VALUES (p_customer_id, p_customer_unique_id, p_zip_code_prefix, p_city, UPPER(p_state));
END $$

DROP PROCEDURE IF EXISTS sp_update_customer $$
CREATE PROCEDURE sp_update_customer (
    IN p_customer_id CHAR(32),
    IN p_city         VARCHAR(100),
    IN p_state        CHAR(2),
    IN p_zip_code_prefix VARCHAR(10)
)
BEGIN
    -- Pass NULL for any field you don't want to change - COALESCE
    -- keeps the existing value in that case.
    UPDATE customers
    SET customer_city            = COALESCE(p_city, customer_city),
        customer_state           = COALESCE(UPPER(p_state), customer_state),
        customer_zip_code_prefix = COALESCE(p_zip_code_prefix, customer_zip_code_prefix)
    WHERE customer_id = p_customer_id;
END $$

DROP PROCEDURE IF EXISTS sp_delete_customer $$
CREATE PROCEDURE sp_delete_customer (
    IN p_customer_id CHAR(32)
)
BEGIN
    -- errno 1451 = "Cannot delete or update a parent row: a foreign key
    -- constraint fails" - i.e. this customer still has orders. We catch
    -- it and re-signal a friendlier, project-specific message instead
    -- of MySQL's generic wording.
    DECLARE EXIT HANDLER FOR 1451
    BEGIN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cannot delete customer: existing orders reference this customer.';
    END;

    DELETE FROM customers WHERE customer_id = p_customer_id;
END $$

-- =====================================================================
-- PRODUCT MANAGEMENT
-- =====================================================================
DROP PROCEDURE IF EXISTS sp_add_product $$
CREATE PROCEDURE sp_add_product (
    IN p_product_id      CHAR(32),
    IN p_category_name   VARCHAR(100),
    IN p_weight_g        INT,
    IN p_length_cm       INT,
    IN p_height_cm       INT,
    IN p_width_cm        INT,
    IN p_photos_qty      INT
)
BEGIN
    INSERT INTO products (product_id, product_category_name, product_photos_qty,
                           product_weight_g, product_length_cm, product_height_cm, product_width_cm)
    VALUES (p_product_id, p_category_name, p_photos_qty,
            p_weight_g, p_length_cm, p_height_cm, p_width_cm);
END $$

DROP PROCEDURE IF EXISTS sp_update_product $$
CREATE PROCEDURE sp_update_product (
    IN p_product_id     CHAR(32),
    IN p_category_name  VARCHAR(100),
    IN p_weight_g       INT,
    IN p_length_cm      INT,
    IN p_height_cm      INT,
    IN p_width_cm       INT
)
BEGIN
    -- Pass NULL for any field you don't want to change.
    UPDATE products
    SET product_category_name = COALESCE(p_category_name, product_category_name),
        product_weight_g       = COALESCE(p_weight_g, product_weight_g),
        product_length_cm      = COALESCE(p_length_cm, product_length_cm),
        product_height_cm      = COALESCE(p_height_cm, product_height_cm),
        product_width_cm        = COALESCE(p_width_cm, product_width_cm)
    WHERE product_id = p_product_id;
END $$

DROP PROCEDURE IF EXISTS sp_delete_product $$
CREATE PROCEDURE sp_delete_product (
    IN p_product_id CHAR(32)
)
BEGIN
    DECLARE EXIT HANDLER FOR 1451
    BEGIN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cannot delete product: it appears in one or more existing orders.';
    END;

    DELETE FROM products WHERE product_id = p_product_id;
END $$

DROP PROCEDURE IF EXISTS sp_search_product $$
CREATE PROCEDURE sp_search_product (
    IN p_keyword VARCHAR(100)
)
BEGIN
    SELECT product_id, product_category_name, product_weight_g
    FROM products
    WHERE product_id = p_keyword
       OR product_category_name LIKE CONCAT('%', p_keyword, '%');
END $$

-- =====================================================================
-- ORDER MANAGEMENT
-- =====================================================================

-- ---------------------------------------------------------------------
-- sp_place_order - the ACID / Atomicity centerpiece of this project.
--
-- p_items_json is a JSON array, one object per line item, e.g.:
--   '[{"product_id":"1eba879220bd0981a0e2fbab499ed4e1",
--      "seller_id":"001cca7ae9ae17fb1caed9dfb1094831",
--      "price":89.90,"freight_value":15.50},
--     {"product_id":"...","seller_id":"...","price":40.00,"freight_value":8.00}]'
--
-- The order header, every order_item row (parsed out of the JSON with
-- JSON_TABLE), and the payment row are all inserted inside ONE
-- transaction. The EXIT HANDLER guarantees that if ANY statement
-- fails - a bad product_id, a bad seller_id, a CHECK constraint
-- violation on price - every insert made so far in this call is
-- rolled back, so you never end up with an order that has items but
-- no payment, or a payment with no matching items.
-- ---------------------------------------------------------------------
DROP PROCEDURE IF EXISTS sp_place_order $$
CREATE PROCEDURE sp_place_order (
    IN  p_customer_id    CHAR(32),
    IN  p_items_json      JSON,
    IN  p_payment_type    VARCHAR(20),
    IN  p_installments    INT,
    OUT p_order_id        CHAR(32)
)
proc_body: BEGIN
    DECLARE v_total DECIMAL(10,2) DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    IF NOT EXISTS (SELECT 1 FROM customers WHERE customer_id = p_customer_id) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No such customer.';
    END IF;

    SET p_order_id = REPLACE(UUID(), '-', '');

    START TRANSACTION;

    INSERT INTO orders (order_id, customer_id, order_status, order_purchase_timestamp)
    VALUES (p_order_id, p_customer_id, 'processing', NOW());

    INSERT INTO order_items (order_id, order_item_id, product_id, seller_id, shipping_limit_date, price, freight_value)
    SELECT p_order_id, jt.item_no, jt.product_id, jt.seller_id,
           DATE_ADD(NOW(), INTERVAL 7 DAY), jt.price, jt.freight_value
    FROM JSON_TABLE(
        p_items_json, '$[*]'
        COLUMNS (
            item_no       FOR ORDINALITY,
            product_id    CHAR(32)      PATH '$.product_id',
            seller_id     CHAR(32)      PATH '$.seller_id',
            price         DECIMAL(10,2) PATH '$.price',
            freight_value DECIMAL(10,2) PATH '$.freight_value'
        )
    ) AS jt;

    SELECT SUM(price + freight_value) INTO v_total
    FROM order_items WHERE order_id = p_order_id;

    INSERT INTO payments (order_id, payment_sequential, payment_type, payment_installments, payment_value)
    VALUES (p_order_id, 1, p_payment_type, p_installments, v_total);

    COMMIT;
END $$

DROP PROCEDURE IF EXISTS sp_cancel_order $$
CREATE PROCEDURE sp_cancel_order (
    IN p_order_id CHAR(32)
)
BEGIN
    DECLARE v_status VARCHAR(20);

    SELECT order_status INTO v_status FROM orders WHERE order_id = p_order_id;

    IF v_status IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Order not found.';
    ELSEIF v_status IN ('delivered', 'canceled') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot cancel: order is already delivered or canceled.';
    ELSE
        UPDATE orders SET order_status = 'canceled' WHERE order_id = p_order_id;
    END IF;
END $$

DROP PROCEDURE IF EXISTS sp_order_history $$
CREATE PROCEDURE sp_order_history (
    IN p_customer_id CHAR(32)
)
BEGIN
    SELECT order_id, order_status, order_purchase_timestamp, product_id, price, freight_value
    FROM view_order_details
    WHERE customer_id = p_customer_id
    ORDER BY order_purchase_timestamp DESC;
END $$

DELIMITER ;
