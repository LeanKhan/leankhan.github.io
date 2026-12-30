-- Find problems first, then load the clean tables.
-- Nothing is guessed: a value that cannot be right is set to null and counted.

-- Customers entered twice: same name once case, spaces and punctuation are ignored.
CREATE VIEW raw.customer_match AS
SELECT customer_id::int,
       min(customer_id::int) OVER (
           PARTITION BY regexp_replace(lower(name), '[^a-z0-9]', '', 'g'), region
       ) AS keep_id
FROM raw.customers;

CREATE TABLE kpi.data_quality AS
SELECT 'Customer entered twice' AS problem,
       (SELECT count(*) FROM raw.customer_match WHERE customer_id <> keep_id) AS rows_found,
       'Merged into the first record' AS action
UNION ALL
SELECT 'Order line repeated',
       (SELECT count(*) - count(DISTINCT line_id) FROM raw.sales_order_lines),
       'Extra copy removed'
UNION ALL
SELECT 'Shipped before it was ordered',
       (SELECT count(*) FROM raw.sales_orders WHERE shipped_date::date < order_date::date),
       'Ship date blanked, order left out of on-time delivery'
UNION ALL
SELECT 'No promised date',
       (SELECT count(*) FROM raw.sales_orders WHERE promised_date IS NULL),
       'Order left out of on-time delivery'
UNION ALL
SELECT 'Negative scrap quantity',
       (SELECT count(*) FROM raw.work_orders WHERE qty_scrap::int < 0),
       'Scrap blanked, work order left out of scrap rate';

INSERT INTO clean.customers
SELECT c.customer_id::int, trim(c.name), c.region, c.segment
FROM raw.customers c
JOIN raw.customer_match m ON m.customer_id = c.customer_id::int
WHERE m.customer_id = m.keep_id;

INSERT INTO clean.products
SELECT product_id::int, sku, name, category, unit_cost::numeric, list_price::numeric, lead_days::int, reorder_point::int
FROM raw.products;

INSERT INTO clean.sales_orders
SELECT o.order_id::int, m.keep_id, o.order_date::date, o.promised_date::date,
       CASE WHEN o.shipped_date::date >= o.order_date::date THEN o.shipped_date::date END,
       o.promised_date IS NULL OR coalesce(o.shipped_date::date < o.order_date::date, false)
FROM raw.sales_orders o
JOIN raw.customer_match m ON m.customer_id = o.customer_id::int;

INSERT INTO clean.sales_order_lines
SELECT DISTINCT ON (line_id::int) line_id::int, order_id::int, product_id::int, quantity::int, unit_price::numeric
FROM raw.sales_order_lines
ORDER BY line_id::int;

INSERT INTO clean.work_orders
SELECT work_order_id::int, product_id::int, start_date::date, finish_date::date, qty_planned::int, qty_good::int,
       CASE WHEN qty_scrap::int >= 0 THEN qty_scrap::int END, scrap_reason
FROM raw.work_orders;

INSERT INTO clean.inventory_daily
SELECT snapshot_date::date, product_id::int, on_hand::int, waiting_qty::int FROM raw.inventory_daily;

INSERT INTO clean.warranty_claims
SELECT claim_id::int, line_id::int, claim_date::date, reason, cost::numeric FROM raw.warranty_claims;
