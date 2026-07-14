# Online Retail Store - DBMS Course Project

A **pure SQL / MySQL** course project - no application layer, no
Python, no web framework. Every piece of functionality (CRUD, order
placement, cancellation, reports, validation, auditing) lives inside
the database itself: as tables, views, stored procedures, and
triggers. You interact with it entirely through the `mysql` command
line client.

It's built on the real **Olist Brazilian E-Commerce Public Dataset**
(sub-sampled to ~2,000 customers, full referential integrity
preserved across all seven tables).

> **Dataset honesty note:** every column in this schema comes straight
> from the real Olist CSVs. No customer names/emails, product names/
> prices, or stock counts were invented - the real dataset simply
> doesn't have those fields. Where a syllabus topic needs something
> the raw data doesn't provide (e.g. "low stock"), this README says so
> explicitly and explains the honest workaround, instead of quietly
> making up numbers. See [Dataset Notes](#dataset-notes).

---

## Table of Contents

- [Project Structure](#project-structure)
- [Setup & Installation](#setup--installation)
- [How to Use This Project](#how-to-use-this-project)
- [Dataset Notes](#dataset-notes)
- [DBMS Concepts Covered](#dbms-concepts-covered)
  1. [Introduction to DBMS](#1-introduction-to-dbms)
  2. [DBMS Architecture and DBA](#2-dbms-architecture-and-dba)
  3. [ER Model](#3-er-model)
  4. [Extended ER (EER) Features](#4-extended-er-eer-features)
  5. [How to Think and Formulate ER Diagrams](#5-how-to-think-and-formulate-er-diagrams)
  6. [Designing the ER Model of Facebook (Case Study)](#6-designing-the-er-model-of-facebook-case-study)
  7. [Relational Model](#7-relational-model)
  8. [ER Model to Relational Model](#8-er-model-to-relational-model)
  9. [Normalization](#9-normalization)
  10. [ACID Properties and Transactions](#10-acid-properties-and-transactions)
  11. [Atomicity Implementation](#11-atomicity-implementation)
  12. [Indexing in DBMS](#12-indexing-in-dbms)
  13. [NoSQL vs SQL Databases](#13-nosql-vs-sql-databases)
  14. [Types of Databases](#14-types-of-databases)
  15. [Clustering and Replication in DBMS](#15-clustering-and-replication-in-dbms)
  16. [Partitioning and Sharding in DBMS](#16-partitioning-and-sharding-in-dbms)
  17. [CAP Theorem](#17-cap-theorem)
  18. [Master-Slave Architecture](#18-master-slave-architecture)
- [Future Scope](#future-scope)

---

## Project Structure

```
Online-Retail-Store-DBMS/
│
├── README.md
├── database.sql        -- schema: tables, PKs, FKs, CHECK constraints
├── insert_data.sql      -- loads the 7 CSVs via LOAD DATA LOCAL INFILE
├── queries.sql          -- ad-hoc SELECTs: View/Search + all 6 reports
├── views.sql            -- reusable joined/aggregated views
├── procedures.sql       -- stored procedures: all CRUD + order placement
├── triggers.sql         -- audit logging + business-rule enforcement
├── indexes.sql          -- extra indexes beyond the auto-indexed PKs/FKs
│
└── dataset/
    ├── customers.csv
    ├── products.csv
    ├── sellers.csv
    ├── orders.csv
    ├── order_items.csv
    ├── payments.csv
    └── reviews.csv
```

## Setup & Installation

Run the `.sql` files **in this exact order** - each one depends on the
one before it:

```bash
cd Online-Retail-Store-DBMS

mysql -u root -p                    < database.sql
mysql -u root -p                    < indexes.sql
mysql --local-infile=1 -u root -p   < insert_data.sql
mysql -u root -p                    < views.sql
mysql -u root -p                    < procedures.sql
mysql -u root -p                    < triggers.sql
```

**Why `--local-infile=1` for that one step:** `insert_data.sql` uses
`LOAD DATA LOCAL INFILE` to bulk-load the CSVs from your machine (the
`LOCAL` keyword is what lets a client-side file be loaded, rather than
requiring the CSV to already sit on the MySQL server itself). If you
get `ERROR 3948: Loading local data is disabled`, run this once first:

```sql
SET GLOBAL local_infile = 1;
```

(or add `local-infile=1` under `[mysqld]` in your `my.cnf` and restart MySQL).

Once all six files have run without errors, everything else -
`queries.sql` - can be run **any time, in any order, as often as you
like**, since those are read-only reports rather than one-time setup.

## How to Use This Project

Every menu action from a typical CRUD app maps directly onto a stored
procedure call. Open a `mysql` session against `online_retail_store`
and run these directly:

```sql
-- Customer Management
CALL sp_add_customer('c0000000000000000000000000000001','u000000000000000000000000000001','01310','sao paulo','SP');
CALL sp_update_customer('c0000000000000000000000000000001', 'rio de janeiro', 'RJ', NULL);
CALL sp_delete_customer('c0000000000000000000000000000001');

-- Product Management
CALL sp_add_product('p0000000000000000000000000000001', 'electronics_test', 500, 20, 10, 15, 2);
CALL sp_update_product('p0000000000000000000000000000001', NULL, 600, NULL, NULL, NULL);
CALL sp_delete_product('p0000000000000000000000000000001');
CALL sp_search_product('beleza');

-- Order Management (see Section 10/11 for why this is JSON-driven)
SET @items = '[{"product_id":"<some product_id>","seller_id":"<some seller_id>","price":89.90,"freight_value":15.50}]';
CALL sp_place_order('<some customer_id>', @items, 'credit_card', 3, @order_id);
SELECT @order_id;

CALL sp_order_history('<some customer_id>');
CALL sp_cancel_order(@order_id);
```

For everything under **Sales & Reports**, just open `queries.sql` and
run the relevant `SELECT` (or query the underlying view directly, e.g.
`SELECT * FROM view_monthly_sales;`).

## Dataset Notes

The real Olist dataset has no customer names/emails, no product
names/prices, and no stock counts - `price` and `freight_value` live
on `order_items` (set per sale, exactly as in the real data), not on
`products`. Two consequences worth knowing before you explore the schema:

- **Product Management** edits category/dimensions, not a name or
  price, because those columns don't exist in the source data.
- **"Low Stock Products"** (in `queries.sql` / `view_product_sales_summary`)
  is reframed as the **least-ordered products**, since that's the
  closest real signal the data provides for "needs attention" - not a
  literal inventory count.

---

## DBMS Concepts Covered

### 1. Introduction to DBMS

A **Database Management System** is software that lets applications
store, retrieve, and manage data without dealing directly with how
that data is physically laid out on disk. Instead of reading and
writing the raw CSVs in `dataset/` by hand (with no guarantees about
consistency, concurrent access, or data validity), a DBMS provides:

- A structured way to define data (tables, columns, types, constraints - `database.sql`)
- A query language (SQL) to insert/read/update/delete data declaratively
- Guarantees around correctness during failures and concurrent use (see [ACID](#10-acid-properties-and-transactions))
- Independence between how data is stored and how it's queried (see [Views](#views.sql) usage throughout)

This project is a direct before/after illustration: the seven raw CSVs
are just files with no relationships enforced between them. Once
loaded into MySQL, the same data gains primary keys, foreign keys,
data types, and indexes - and nothing querying it ever has to worry
about a customer being deleted while they still have live orders,
because the DBMS itself refuses to allow it (tested directly in
[Section 10](#10-acid-properties-and-transactions)).

### 2. DBMS Architecture and DBA

A typical DBMS has a **three-tier internal architecture**:

1. **External / View level** - what a query sees. In this project,
   that's literally the `CREATE VIEW` layer in `views.sql`: `view_monthly_sales`
   presents a clean, pre-aggregated result without exposing the
   `orders` + `order_items` JOIN underneath it.
2. **Conceptual / Logical level** - the full schema: all tables,
   columns, constraints, and relationships, independent of any one
   query. That's exactly what `database.sql` defines.
3. **Internal / Physical level** - how data is actually stored on
   disk: B+ tree index structures, InnoDB page layout, buffer pool
   caching. Every `CREATE INDEX` statement in `indexes.sql` is a
   request to this layer to build an extra on-disk structure for
   faster lookups (see [Indexing](#12-indexing-in-dbms)).

The **Database Administrator (DBA)** owns the conceptual and physical
levels: designing schemas, managing permissions, tuning indexes,
planning backups, monitoring performance. In this project, running
`database.sql`/`indexes.sql` and deciding what to index in the first
place is exactly DBA-level work - and so would be planning the
replication/partitioning strategies in [Sections 15-16](#15-clustering-and-replication-in-dbms)
if this store's data ever outgrew one server.

### 3. ER Model

The Entity-Relationship model is the design step before any SQL is
written: identify entities (things), their attributes (properties),
and the relationships between them.

**Entities in this project:** Customer, Product, Order, Seller,
Payment, Review, and the associative entity Order_Item.

```mermaid
erDiagram
    CUSTOMER ||--o{ ORDER : places
    ORDER ||--|{ ORDER_ITEM : contains
    PRODUCT ||--o{ ORDER_ITEM : "appears in"
    SELLER ||--o{ ORDER_ITEM : sells
    ORDER ||--o{ PAYMENT : "paid via"
    ORDER ||--o{ REVIEW : receives

    CUSTOMER {
        char customer_id PK
        char customer_unique_id
        varchar customer_zip_code_prefix
        varchar customer_city
        char customer_state
    }
    SELLER {
        char seller_id PK
        varchar seller_zip_code_prefix
        varchar seller_city
        char seller_state
    }
    PRODUCT {
        char product_id PK
        varchar product_category_name
        int product_weight_g
        int product_length_cm
        int product_height_cm
        int product_width_cm
    }
    ORDER {
        char order_id PK
        char customer_id FK
        varchar order_status
        datetime order_purchase_timestamp
    }
    ORDER_ITEM {
        char order_id FK
        int order_item_id
        char product_id FK
        char seller_id FK
        decimal price
        decimal freight_value
    }
    PAYMENT {
        char order_id FK
        int payment_sequential
        varchar payment_type
        int payment_installments
        decimal payment_value
    }
    REVIEW {
        char review_id PK
        char order_id FK
        tinyint review_score
    }
```

**Relationships and their cardinalities:**
- Customer **(1)** ---- **(M)** Order - a customer can place many orders; every order belongs to exactly one customer.
- Order **(1)** ---- **(M)** Order_Item - an order contains many line items.
- Product **(1)** ---- **(M)** Order_Item and Seller **(1)** ---- **(M)** Order_Item - together these resolve what is conceptually a Product-Order-Seller many-to-many relationship (see [Section 4](#4-extended-er-eer-features)).
- Order **(1)** ---- **(M)** Payment - orders can be split across multiple payment methods/installments, so this is one-to-many, not one-to-one.
- Order **(1)** ---- **(M)** Review - the real data occasionally has more than one review per order, so this is one-to-many rather than one-to-one.

### 4. Extended ER (EER) Features

Extended ER adds constructs beyond the basic ER model: **generalization**,
**specialization**, **aggregation**, and **associative entities**. This
project uses associative entities directly, and there's a natural
generalization worth discussing even though it isn't implemented:

- **Associative entity (used in this project):** `order_items` is the
  textbook example. "Orders contain Products sold by Sellers" is
  conceptually a three-way many-to-many relationship, which a simple
  ER line can't represent. Instead, `order_items` becomes its own
  table with a composite primary key `(order_id, order_item_id)` and
  foreign keys out to all three participants.
- **Aggregation (conceptual, not implemented):** if this project
  needed to track "who approved a bulk order for a corporate account,"
  the whole Order+Order_Item+Payment relationship could be treated as
  one aggregated object that a new `Approval` entity relates to -
  aggregation lets you build a relationship on top of a relationship.
- **Generalization/Specialization (a natural extension, not
  implemented here):** `customers` and `sellers` share several
  attributes (`*_zip_code_prefix`, `*_city`, `*_state`). In a fuller
  EER diagram, both could be specializations of a generic `Party`
  superclass. This project keeps them as two separate tables instead,
  because the real dataset never treats a customer and a seller as
  interchangeable, and forcing them into one shared superclass would
  add a JOIN to every query without saving any real duplication (they
  only share three columns, nothing more).

### 5. How to Think and Formulate ER Diagrams

A repeatable process for turning a word problem into an ER diagram:

1. **Read the requirements and underline nouns.** For this project:
   "customers place orders containing products sold by sellers, paid
   for by one or more payments, and later reviewed" - underline
   Customer, Order, Product, Seller, Payment, Review.
2. **Decide entity vs. attribute.** A noun becomes an attribute (not
   its own entity) if it has no independent existence and no
   attributes of its own worth tracking. `order_status` is an
   attribute of Order, not its own entity, because nothing else ever
   needs to reference "processing" as a standalone object.
3. **Find the verbs connecting entities** - these become
   relationships: "places," "contains," "sells," "paid via," "receives"
   in Section 3's diagram are exactly this step.
4. **Determine cardinality for each relationship** by asking, for one
   record on each side, "how many of the other side can it have?" One
   customer can have many orders, but one order belongs to exactly one
   customer -> 1:M.
5. **Find many-to-many relationships and resolve them** with an
   associative entity before touching SQL - this is what turned
   "Orders contain Products" into `order_items` in Section 4.
6. **Only after all of this, translate to tables** (Section 8). Writing
   `CREATE TABLE` statements before finishing steps 1-5 is the most
   common reason student schemas end up with fields that should have
   been separate tables (repeating groups) - exactly what normalization
   (Section 9) has to clean up after the fact if this step is skipped.

### 6. Designing the ER Model of Facebook (Case Study)

A classic ER-modeling exercise (unrelated to the retail schema above),
included here purely as a worked example of applying Section 5's
methodology to a much richer, social-graph-style domain.

**Entities:** User, Post, Comment, Photo/Album, Page, Group, Event.

**Key relationships and why they're modeled that way:**
- **User -- friends with -- User**: a *recursive* (self-referencing)
  many-to-many relationship. Resolved with an associative entity
  `Friendship(user_id_1, user_id_2, status, since_date)`, because a
  friendship itself has attributes (status: pending/accepted, a
  timestamp) - it isn't just a bare link.
- **User -- posts -- Post**: one-to-many. A post always has exactly
  one author.
- **User -- likes -- Post** and **User -- comments on -- Post**: both
  many-to-many, each resolved with its own associative entity (`Like`,
  `Comment`), because a "like" needs a timestamp and a "comment" needs
  its own text content and timestamp - neither can be a plain link.
- **User -- member of -- Group/Page**: many-to-many, resolved with a
  `Membership` associative entity carrying a `role` attribute (member,
  admin, moderator).
- **Post -- has -- Comment**: one-to-many, and `Comment` can
  recursively reference another `Comment` as its parent (for threaded
  replies) - the same recursive-relationship idea as friendship,
  applied to a different entity.

The point of walking through Facebook specifically is that almost
every relationship here *looks* simple until you ask "does this
relationship itself need an attribute (a date, a status, a role)?" -
the moment the answer is yes, it can no longer be a bare line in the
ER diagram; it needs its own associative entity, exactly as
`order_items`, `Like`, `Comment`, and `Membership` all are.

### 7. Relational Model

The relational model represents all data as **relations** (tables): a
relation is a set of **tuples** (rows), each tuple assigning a value
from an appropriate **domain** to every **attribute** (column). Two
rules follow directly from that definition, both enforced by
`database.sql`:

- Every tuple must be unique - enforced by a `PRIMARY KEY` on every
  table (a single column like `customer_id`, or a composite key like
  `(order_id, order_item_id)` on `order_items`, where no single column
  is unique on its own).
- Every attribute must hold a single, atomic value from its domain -
  no repeating groups, no comma-separated lists in one cell. This is
  why `order_items` is its own table instead of an `items` column
  bolted onto `orders` - see [Section 9](#9-normalization) for the
  formal justification.

The complete relational schema this project produces:

```
customers(customer_id, customer_unique_id, customer_zip_code_prefix, customer_city, customer_state)
sellers(seller_id, seller_zip_code_prefix, seller_city, seller_state)
products(product_id, product_category_name, product_name_lenght, product_description_lenght,
         product_photos_qty, product_weight_g, product_length_cm, product_height_cm, product_width_cm)
orders(order_id, customer_id, order_status, order_purchase_timestamp, order_approved_at,
       order_delivered_carrier_date, order_delivered_customer_date, order_estimated_delivery_date)
order_items(order_id, order_item_id, product_id, seller_id, shipping_limit_date, price, freight_value)
payments(order_id, payment_sequential, payment_type, payment_installments, payment_value)
reviews(review_id, order_id, review_score, review_comment_title, review_comment_message,
        review_creation_date, review_answer_timestamp)
order_status_log(log_id, order_id, old_status, new_status, changed_at)
```
(The first column(s) listed in each relation is its primary key;
foreign keys are `customer_id` in `orders`, and `order_id`/`product_id`/
`seller_id` in `order_items`, `payments`, `reviews`, `order_status_log`.)

### 8. ER Model to Relational Model

The ER diagram in Section 3 was converted to the tables in Section 7
using the standard mapping rules:

| Rule | Applied where |
|---|---|
| Each **strong entity** becomes a table; its attributes become columns; its identifier becomes the primary key. | `customers`, `sellers`, `products` map directly this way. |
| A **1:M relationship** is implemented by placing the "1" side's primary key as a foreign key on the "M" side. | `customer_id` is a foreign key column inside `orders`, not the other way around, because one customer has many orders. |
| A **weak entity** gets a composite primary key made of its own partial key plus the owning entity's key. | `payments`'s primary key is `(order_id, payment_sequential)` - `payment_sequential` alone (1, 2, 3...) means nothing without knowing which order it belongs to. |
| An **associative entity** (used to resolve M:N) becomes its own table whose primary key is the combination of foreign keys to all entities it connects. | `order_items`'s primary key is `(order_id, order_item_id)`, with foreign keys out to `orders`, `products`, and `sellers`. |
| Multi-valued attributes become their own table. | Not needed here - every attribute in the source CSVs is single-valued. |

### 9. Normalization

Normalization organizes columns and tables to minimize redundancy and
avoid update/insert/delete anomalies. Walking this schema through the
standard normal forms:

- **1NF (atomic values, no repeating groups):** satisfied everywhere -
  `order_items` exists specifically so an order with 5 products
  doesn't need 5 columns (`product_1, product_2, ...`) or one
  comma-separated cell. Each product line is its own row.
- **2NF (no partial dependency on part of a composite key):**
  satisfied on `order_items` and `payments`. In `order_items`, every
  non-key column (`price`, `freight_value`, `product_id`, `seller_id`)
  depends on the *whole* composite key `(order_id, order_item_id)`,
  not just `order_id` alone - `price` genuinely varies per line item.
- **3NF (no transitive dependency of non-key columns on other
  non-key columns):** satisfied because `product_category_name` lives
  in `products` and is looked up via `product_id`, rather than being
  copied onto every `order_items` row (which would make it
  transitively dependent on `order_items.product_id` and go stale if a
  product's category were ever corrected).

**A concrete anomaly this design avoids:** if category names were
duplicated onto every `order_items` row instead of living once in
`products`, correcting a mis-categorized product would require
updating every historical order line for that product (an **update
anomaly**), and a product with zero sales so far would have nowhere to
record its category at all (an **insertion anomaly**). Keeping
`products` normalized avoids both.

### 10. ACID Properties and Transactions

Every multi-step write in this project that must succeed or fail as
one unit is wrapped in a **transaction** inside `procedures.sql`. The
clearest example is `sp_place_order`, which inserts one row into
`orders`, one-or-more rows into `order_items` (via `JSON_TABLE` - see
[Section 11](#11-atomicity-implementation)), and one row into
`payments` - three kinds of inserts that must all happen together.

- **Atomicity** - all inserts commit, or none do. If an item's
  `product_id` doesn't exist, MySQL raises a foreign-key error, the
  procedure's `EXIT HANDLER` runs `ROLLBACK`, and the order header that
  was already inserted is undone too. You never end up with an order
  that has no items.
- **Consistency** - every commit leaves the database satisfying all
  declared constraints (foreign keys, `CHECK (review_score BETWEEN 1
  AND 5)`, `CHECK (price >= 0 AND freight_value >= 0)`, `NOT NULL`s).
  A transaction that would violate one of these is rejected rather
  than partially applied.
- **Isolation** - concurrent transactions (two customers placing
  orders at the same time) don't see each other's uncommitted changes.
  InnoDB's default isolation level, `REPEATABLE READ`, is what every
  procedure here relies on implicitly, without overriding it.
- **Durability** - once a procedure's `COMMIT` returns successfully,
  the order survives even if the MySQL server crashes immediately
  afterward, because InnoDB has already written it to its redo log on
  disk (see [Section 11](#11-atomicity-implementation)).

```sql
-- procedures.sql - sp_place_order (simplified)
DECLARE EXIT HANDLER FOR SQLEXCEPTION
BEGIN
    ROLLBACK;
    RESIGNAL;
END;

START TRANSACTION;
INSERT INTO orders (...) VALUES (...);
INSERT INTO order_items (...) SELECT ... FROM JSON_TABLE(p_items_json, ...) AS jt;
INSERT INTO payments (...) VALUES (...);
COMMIT;
```

**Tested directly:** passing a JSON item list containing a
non-existent `product_id` was used to verify this rollback actually
happens - the foreign key violation on the `order_items` insert
propagated up, the handler rolled back, and the row count in `orders`
came back unchanged (no orphaned order header was left behind).

### 11. Atomicity Implementation

Conceptually, how does InnoDB actually *guarantee* atomicity and
durability, rather than just promising it? Two logging mechanisms make
it possible:

- **Undo log** - before a row is modified, InnoDB writes the *old*
  version of that row to the undo log. If a transaction rolls back (as
  in `sp_place_order`'s `EXIT HANDLER`, or `sp_cancel_order`'s rejected
  attempts), InnoDB uses the undo log to restore every row it touched
  back to its pre-transaction state. This also underpins `REPEATABLE
  READ` isolation: other transactions can still read the old,
  consistent version of a row via the undo log while yours is
  uncommitted.
- **Redo log (write-ahead logging)** - before a transaction commits,
  InnoDB writes the *change itself* to a sequential, append-only redo
  log on disk, and only then acknowledges the commit. If MySQL crashes
  right after a `COMMIT` returns, the in-memory data pages might not
  have been flushed to their final location yet - but on restart,
  InnoDB replays the redo log to reconstruct exactly the committed
  state.

Put together: **undo log -> rollback support (Atomicity)**, **redo log
-> crash recovery (Durability)**. This is why `database.sql` explicitly
sets `ENGINE = InnoDB` on every table - MySQL's other common engine,
MyISAM, implements neither log and therefore can't support transactions
or foreign keys at all, which would make `sp_place_order`'s atomicity
guarantee impossible.

**A design decision worth explaining - why JSON_TABLE:** a stored
procedure's parameter list is fixed at creation time, so it can't
natively accept "however many order items the caller wants" as
separate scalar parameters. `sp_place_order` instead accepts one `JSON`
parameter (an array of item objects) and uses MySQL 8's `JSON_TABLE()`
function to expand it into rows inside a single `INSERT ... SELECT`,
so an order with 1 item and an order with 10 items both still complete
inside the exact same one transaction.

### 12. Indexing in DBMS

An index is an auxiliary on-disk data structure (InnoDB uses a
**B+ tree**) that lets MySQL locate rows matching a condition without
scanning every row in the table. Every primary key and foreign key in
this schema is automatically indexed by InnoDB. On top of that,
`indexes.sql` adds these deliberately, matched to how `queries.sql`'s
reports and `views.sql`'s views actually query the data:

```sql
CREATE INDEX idx_orders_status        ON orders (order_status);
CREATE INDEX idx_orders_purchase_date ON orders (order_purchase_timestamp);
CREATE INDEX idx_products_category    ON products (product_category_name);
CREATE INDEX idx_payments_type        ON payments (payment_type);
CREATE INDEX idx_reviews_score        ON reviews (review_score);
CREATE INDEX idx_status_log_order     ON order_status_log (order_id);
```

- `idx_orders_purchase_date` speeds up `view_monthly_sales`, which
  groups by `DATE_FORMAT(order_purchase_timestamp, '%Y-%m')`.
- `idx_products_category` speeds up `view_revenue_by_category` and
  `sp_search_product`, both of which filter/group on
  `product_category_name`.
- `idx_payments_type` speeds up `view_payment_method_summary`'s
  `GROUP BY payment_type`.

**Trade-off worth stating explicitly:** indexes make `SELECT`s faster
but make every `INSERT`/`UPDATE`/`DELETE` slightly slower, because the
index structure itself has to be updated too - and each index takes
extra disk space. That's why this project only indexes columns
actually filtered, joined, or grouped on by the views/reports, rather
than indexing every column "just in case."

### 13. NoSQL vs SQL Databases

| | SQL (this project uses MySQL) | NoSQL |
|---|---|---|
| Schema | Fixed, defined up front (`database.sql`) | Flexible/schema-less |
| Data model | Tables of rows with relationships enforced by foreign keys | Documents, key-value pairs, wide-columns, or graphs |
| Consistency | Strong (ACID), enforced by the engine itself | Often eventual consistency, tunable per-operation |
| Query language | SQL (declarative, joins) | Varies by product (e.g. MongoDB's query API, or simple key lookups) |
| Scaling style | Traditionally vertical (bigger server); horizontal via sharding is possible but harder ([Section 16](#16-partitioning-and-sharding-in-dbms)) | Usually designed for horizontal scaling from day one |
| Best fit | Data with clear relationships and integrity requirements | High write throughput, flexible/evolving schemas, huge horizontal scale |

**Why this project uses SQL:** the whole domain - customers who place
orders that reference products from sellers, get paid for via
payments, and reviewed afterward - is relationships. The foreign keys
in Section 8 aren't incidental; `sp_delete_customer` actively relies on
them to reject a customer deletion that would orphan their order
history (tested directly - deleting a customer with existing orders
raises a foreign key error, caught and re-signaled as a friendly
message). A document database would either have to duplicate data
across documents or resolve those same relationships in application
code instead of letting the DBMS enforce them.

### 14. Types of Databases

- **Relational (SQL)** - data in tables with enforced relationships;
  this project's category (MySQL).
- **Document** - JSON-like documents (e.g. MongoDB); good when each
  record is naturally self-contained and nested.
- **Key-Value** - simplest model, a value looked up by a unique key
  (e.g. Redis); good for caching and session storage.
- **Wide-Column** - rows can have different columns from each other,
  optimized for huge datasets (e.g. Cassandra, HBase).
- **Graph** - nodes and edges as first-class citizens, optimized for
  traversing relationships (e.g. Neo4j); would suit the Facebook
  friendship model from Section 6 very well, since "friends of
  friends" queries are exactly what graph databases are built for.
- **Time-Series** - optimized for timestamped data points (e.g.
  InfluxDB); would suit high-frequency stock price or sensor data
  better than what this project stores.

This project's data - customers, fixed product attributes, discrete
orders - is a textbook fit for the relational model, since almost
every view/query in this project is fundamentally a join across two or
three tables.

### 15. Clustering and Replication in DBMS

- **Clustering** groups multiple database server instances together so
  they act as one logical system, usually for high availability - if
  one node fails, another takes over with minimal downtime.
- **Replication** keeps copies of the same data on multiple servers.
  The most common form is **asynchronous replication**: a primary
  server accepts writes and streams its changes to one or more
  replicas, which apply them slightly after the fact.

This project runs on a single MySQL instance, appropriate for its
current ~2,000-customer scale and a course deliverable. If this store's
traffic grew, the natural next step would be **read replicas**: every
query in `queries.sql` (all read-only) could be pointed at a replica
connection, while `sp_place_order`/`sp_cancel_order` stay on the
primary - immediately reducing load on the primary without any schema
change, because none of the reports need up-to-the-millisecond freshness.

### 16. Partitioning and Sharding in DBMS

- **Partitioning** splits one large table into smaller physical pieces
  *on the same server*, transparent to queries. MySQL supports this
  natively, e.g. partitioning `orders` by year:
  ```sql
  -- Illustrative only - not applied in database.sql, since MySQL
  -- requires every unique key (including the PRIMARY KEY) to contain
  -- the partitioning column, which would force order_id + a year
  -- column into every foreign key that references orders. Shown here
  -- purely to demonstrate the syntax and reasoning for this topic.
  ALTER TABLE orders
  PARTITION BY RANGE (YEAR(order_purchase_timestamp)) (
      PARTITION p2016 VALUES LESS THAN (2017),
      PARTITION p2017 VALUES LESS THAN (2018),
      PARTITION p2018 VALUES LESS THAN (2019),
      PARTITION pmax  VALUES LESS THAN MAXVALUE
  );
  ```
  `view_monthly_sales` is exactly the kind of query that benefits:
  MySQL can skip entire partitions (years) that don't match the query
  instead of scanning the whole table.
- **Sharding** splits one large table across *multiple separate
  database servers*, usually by a shard key. For this project,
  sharding `customers` (and everything that references a given
  customer) by `customer_state` would be a natural key: Southeast-region
  customers' data on one server, Northeast-region on another - trading
  the ability to do simple, single-server cross-region joins for the
  ability to scale writes horizontally past what one server can handle.

Partitioning and sharding solve the same underlying problem (a table
too large for good performance) at two different scopes: one server
vs. many.

### 17. CAP Theorem

The CAP theorem states that a distributed data system can only
guarantee two of the following three properties at the same time,
during a network partition:

- **Consistency** - every read receives the most recent write (or an error).
- **Availability** - every request receives a (non-error) response, even if it isn't the most recent write.
- **Partition Tolerance** - the system keeps operating despite network failures splitting it into isolated groups.

Since network partitions are unavoidable in any real distributed
system, the practical choice is really between **CP** (consistent but
may refuse requests during a partition) and **AP** (available but may
serve stale data during a partition).

MySQL, run as a single primary with replicas ([Section 15](#15-clustering-and-replication-in-dbms)),
is best classified as **CP-leaning**: a write to the primary is the
single source of truth, and if the primary is unreachable,
`sp_place_order` would simply fail rather than silently accept an
order that might conflict with another server's view of state. Many
NoSQL systems (e.g. Cassandra) default to **AP** instead, favoring
"always accept the write, reconcile later" - reasonable for, say, a
social media "like" counter, but risky for financial data like
`payments.payment_value` here, where two servers disagreeing about a
payment total is a real problem, not a cosmetic inconsistency.

### 18. Master-Slave Architecture

Master-Slave (also called primary-replica) is the standard topology
for MySQL replication:

- The **master (primary)** accepts all writes (`INSERT`/`UPDATE`/`DELETE`).
- One or more **slaves (replicas)** continuously receive and apply the
  master's binary log of changes, keeping a near-real-time copy of the data.
- Slaves typically serve **read-only** traffic, spreading read load
  across multiple servers while writes stay centralized and consistent
  on the master.

```
                 writes
 sp_place_order  ───────────────►  MASTER (MySQL)
 sp_cancel_order                        │  replicates
                          ┌──────────────┼──────────────┐
                          ▼              ▼              ▼
                     REPLICA 1      REPLICA 2      REPLICA 3
                    (read-only)    (read-only)    (read-only)
                          ▲
                          │ reads
                  queries.sql / views.sql
```

**How it maps to this project:** every stored procedure that writes
(`sp_place_order`, `sp_cancel_order`, `sp_add_customer`, etc.) would
always go to the master, while every query in `queries.sql` (all
read-only) could be pointed at any replica without risking a write
conflict. If the master fails, one replica is promoted to the new
master (**failover**) - MySQL's built-in binlog-based replication is
the direct, practical building block behind both this section and
[CAP theorem](#17-cap-theorem) above.

---

## Future Scope

- Point `queries.sql` at a read-replica connection once real
  replication is set up, to demonstrate Master-Slave reads in practice.
- Add role-based access (a separate read-only MySQL user for reports, a
  write user limited to calling the stored procedures) to demonstrate
  DBA-style access control from [Section 2](#2-dbms-architecture-and-dba).
- Add `EXPLAIN ANALYZE` output capture for each report in `queries.sql`
  as a small "query plan" reference file, to make the indexing
  discussion in [Section 12](#12-indexing-in-dbms) interactive.
- Extend `sp_place_order`'s JSON-array approach to `sp_update_order_items`,
  so an existing order's line items can be modified after the fact
  within the same atomic-transaction pattern.
