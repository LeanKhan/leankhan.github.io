-- Raw tables hold the export exactly as received (all text).
-- Clean tables have types, keys and rules that reject bad rows.
DROP SCHEMA IF EXISTS raw, clean, kpi CASCADE;
CREATE SCHEMA raw;
CREATE SCHEMA clean;
CREATE SCHEMA kpi;

CREATE TABLE raw.customers (customer_id text, name text, region text, segment text);
CREATE TABLE raw.products (product_id text, sku text, name text, category text, unit_cost text, list_price text, lead_days text, reorder_point text);
CREATE TABLE raw.sales_orders (order_id text, customer_id text, order_date text, promised_date text, shipped_date text);
CREATE TABLE raw.sales_order_lines (line_id text, order_id text, product_id text, quantity text, unit_price text);
CREATE TABLE raw.work_orders (work_order_id text, product_id text, start_date text, finish_date text, qty_planned text, qty_good text, qty_scrap text, scrap_reason text);
CREATE TABLE raw.inventory_daily (snapshot_date text, product_id text, on_hand text, waiting_qty text);
CREATE TABLE raw.warranty_claims (claim_id text, line_id text, claim_date text, reason text, cost text);

CREATE TABLE clean.customers (
    customer_id int PRIMARY KEY,
    name        text NOT NULL,
    region      text NOT NULL,
    segment     text NOT NULL CHECK (segment IN ('Dealer', 'Farm'))
);
CREATE TABLE clean.products (
    product_id    int PRIMARY KEY,
    sku           text NOT NULL UNIQUE,
    name          text NOT NULL,
    category      text NOT NULL,
    unit_cost     numeric(10,2) NOT NULL CHECK (unit_cost > 0),
    list_price    numeric(10,2) NOT NULL CHECK (list_price > 0),
    lead_days     int NOT NULL,
    reorder_point int NOT NULL
);
CREATE TABLE clean.sales_orders (
    order_id      int PRIMARY KEY,
    customer_id   int NOT NULL REFERENCES clean.customers,
    order_date    date NOT NULL,
    promised_date date,
    shipped_date  date,
    date_problem  boolean NOT NULL,       -- true: leave out of on-time delivery
    CHECK (shipped_date >= order_date)
);
CREATE TABLE clean.sales_order_lines (
    line_id    int PRIMARY KEY,
    order_id   int NOT NULL REFERENCES clean.sales_orders,
    product_id int NOT NULL REFERENCES clean.products,
    quantity   int NOT NULL CHECK (quantity > 0),
    unit_price numeric(10,2) NOT NULL
);
CREATE TABLE clean.work_orders (
    work_order_id int PRIMARY KEY,
    product_id    int NOT NULL REFERENCES clean.products,
    start_date    date NOT NULL,
    finish_date   date NOT NULL,
    qty_planned   int NOT NULL,
    qty_good      int NOT NULL,
    qty_scrap     int CHECK (qty_scrap >= 0),   -- null: recorded value was impossible
    scrap_reason  text,
    CHECK (finish_date >= start_date)
);
CREATE TABLE clean.inventory_daily (
    snapshot_date date NOT NULL,
    product_id    int NOT NULL REFERENCES clean.products,
    on_hand       int NOT NULL CHECK (on_hand >= 0),
    waiting_qty   int NOT NULL,
    PRIMARY KEY (snapshot_date, product_id)
);
CREATE TABLE clean.warranty_claims (
    claim_id   int PRIMARY KEY,
    line_id    int NOT NULL REFERENCES clean.sales_order_lines,
    claim_date date NOT NULL,
    reason     text NOT NULL,
    cost       numeric(10,2) NOT NULL
);
