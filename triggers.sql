-- =====================================================================
-- Online Retail Store - DBMS Project
-- triggers.sql
--
-- Triggers enforce rules and log history AT THE TABLE LEVEL, so they
-- apply no matter how a row gets changed - through a stored procedure
-- in procedures.sql, or through a raw UPDATE/INSERT typed directly
-- into the MySQL client. That's the key difference from the checks
-- already inside procedures.sql: those only protect you if you go
-- through the procedure; these protect the data itself.
--
-- Run this AFTER database.sql (order_status_log must already exist).
-- =====================================================================

USE online_retail_store;

DELIMITER $$

-- ---------------------------------------------------------------------
-- trg_orders_status_audit
-- Every time an order's status actually changes, record the before/
-- after values in order_status_log. This is what lets you answer
-- "when did this order move from processing to shipped?" later,
-- without the orders table itself needing a full history of its own.
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_orders_status_audit $$
CREATE TRIGGER trg_orders_status_audit
AFTER UPDATE ON orders
FOR EACH ROW
BEGIN
    IF NOT (OLD.order_status <=> NEW.order_status) THEN
        INSERT INTO order_status_log (order_id, old_status, new_status, changed_at)
        VALUES (NEW.order_id, OLD.order_status, NEW.order_status, NOW());
    END IF;
END $$

-- ---------------------------------------------------------------------
-- trg_prevent_reopen_delivered_order
-- Defense-in-depth alongside sp_cancel_order's own check: even if
-- someone bypasses the procedure and runs a raw UPDATE, a delivered
-- order can never be moved to any other status at the table level.
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_prevent_reopen_delivered_order $$
CREATE TRIGGER trg_prevent_reopen_delivered_order
BEFORE UPDATE ON orders
FOR EACH ROW
BEGIN
    IF OLD.order_status = 'delivered' AND NEW.order_status <> 'delivered' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Cannot change the status of an order that has already been delivered.';
    END IF;
END $$

-- ---------------------------------------------------------------------
-- trg_order_items_validate
-- Belt-and-braces validation on order_items beyond the CHECK
-- constraint in database.sql: guarantees shipping_limit_date is never
-- earlier than the order's own purchase timestamp. This is a
-- CROSS-TABLE rule, which a plain CHECK constraint cannot express at
-- all (CHECK can only see columns within the same row/table) - a
-- concrete example of something only a trigger (or application code)
-- can enforce.
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_order_items_validate $$
CREATE TRIGGER trg_order_items_validate
BEFORE INSERT ON order_items
FOR EACH ROW
BEGIN
    DECLARE v_purchase_ts DATETIME;

    SELECT order_purchase_timestamp INTO v_purchase_ts
    FROM orders WHERE order_id = NEW.order_id;

    IF v_purchase_ts IS NOT NULL AND NEW.shipping_limit_date < v_purchase_ts THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'shipping_limit_date cannot be before the order was purchased.';
    END IF;
END $$

-- ---------------------------------------------------------------------
-- trg_reviews_validate_dates
-- Guarantees a review's answer timestamp is never before its own
-- creation timestamp - a data-quality rule that a simple CHECK
-- constraint comparing two columns can express in MySQL 8, but is
-- shown here as a trigger to demonstrate the trigger-based alternative
-- (useful once the rule becomes more complex than a single comparison).
-- ---------------------------------------------------------------------
DROP TRIGGER IF EXISTS trg_reviews_validate_dates $$
CREATE TRIGGER trg_reviews_validate_dates
BEFORE INSERT ON reviews
FOR EACH ROW
BEGIN
    IF NEW.review_answer_timestamp < NEW.review_creation_date THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'review_answer_timestamp cannot be before review_creation_date.';
    END IF;
END $$

DELIMITER ;
