-- One view per KPI. Definitions are written out in README.md.

-- Last day covered by the export
CREATE VIEW kpi.as_of AS SELECT max(snapshot_date) AS as_of FROM clean.inventory_daily;

-- 1. ON-TIME DELIVERY: orders due in the month that shipped on or before the promised date.
--    Counted by due date, so an order that is late and still open counts as a miss.
CREATE VIEW kpi.order_delivery AS
SELECT o.order_id, o.customer_id, o.order_date, o.promised_date, o.shipped_date,
       coalesce(o.shipped_date <= o.promised_date, false) AS on_time,
       greatest(coalesce(o.shipped_date, a.as_of) - o.promised_date, 0) AS days_late
FROM clean.sales_orders o CROSS JOIN kpi.as_of a
WHERE NOT o.date_problem AND o.promised_date <= a.as_of;

CREATE VIEW kpi.on_time_monthly AS
SELECT date_trunc('month', promised_date)::date AS month,
       count(*) AS orders_due,
       count(*) FILTER (WHERE on_time) AS on_time,
       round(100.0 * count(*) FILTER (WHERE on_time) / count(*), 1) AS on_time_pct
FROM kpi.order_delivery GROUP BY 1;

-- 2. STOCK-OUT DAYS: days when waiting orders needed more than was on the shelf.
CREATE VIEW kpi.stockout_monthly AS
SELECT date_trunc('month', snapshot_date)::date AS month, product_id,
       count(*) AS days,
       count(*) FILTER (WHERE waiting_qty > on_hand) AS short_days,
       round(100.0 * count(*) FILTER (WHERE waiting_qty > on_hand) / count(*), 1) AS short_pct
FROM clean.inventory_daily GROUP BY 1, 2;

-- 3. SCRAP RATE: scrapped units / units made, by the month the work order finished.
CREATE VIEW kpi.scrap_monthly AS
SELECT date_trunc('month', finish_date)::date AS month, product_id,
       sum(qty_good + qty_scrap) AS made, sum(qty_scrap) AS scrap,
       round(100.0 * sum(qty_scrap) / sum(qty_good + qty_scrap), 1) AS scrap_pct
FROM clean.work_orders WHERE qty_scrap IS NOT NULL GROUP BY 1, 2;

-- 4. WARRANTY CLAIM RATE: units claimed within 180 days of shipping / units shipped, by ship month.
--    Only ship months where every order has had its full 180 days are included.
--    Without this rule recent months always look better than they are.
CREATE VIEW kpi.warranty_monthly AS
WITH shipped AS (
    SELECT l.line_id, l.product_id, l.quantity, o.shipped_date,
           date_trunc('month', o.shipped_date)::date AS month
    FROM clean.sales_order_lines l
    JOIN clean.sales_orders o USING (order_id)
    WHERE o.shipped_date IS NOT NULL
), claims AS (
    SELECT s.line_id, count(*) AS claims
    FROM clean.warranty_claims c JOIN shipped s USING (line_id)
    WHERE c.claim_date <= s.shipped_date + 180
    GROUP BY 1
)
SELECT s.month, s.product_id, sum(s.quantity) AS units, coalesce(sum(c.claims), 0) AS claims,
       round(100.0 * coalesce(sum(c.claims), 0) / sum(s.quantity), 2) AS claim_pct
FROM shipped s LEFT JOIN claims c USING (line_id) CROSS JOIN kpi.as_of a
WHERE (s.month + interval '1 month - 1 day')::date + 180 <= a.as_of
GROUP BY 1, 2;

-- WHY ORDERS WERE LATE: products on the order that were short on the promised date.
-- An order can count for more than one product.
CREATE VIEW kpi.late_causes AS
SELECT d.order_id, d.promised_date, l.product_id
FROM kpi.order_delivery d
JOIN clean.sales_order_lines l USING (order_id)
JOIN clean.inventory_daily i ON i.product_id = l.product_id AND i.snapshot_date = d.promised_date
WHERE NOT d.on_time AND i.waiting_qty > i.on_hand;

-- Value of late orders, ranked by customer
CREATE VIEW kpi.late_by_customer AS
SELECT c.name, c.region, c.segment, count(DISTINCT d.order_id) AS late_orders,
       sum(l.quantity * l.unit_price) AS late_value,
       rank() OVER (ORDER BY sum(l.quantity * l.unit_price) DESC) AS value_rank
FROM kpi.order_delivery d
JOIN clean.sales_order_lines l USING (order_id)
JOIN clean.customers c USING (customer_id)
WHERE NOT d.on_time
GROUP BY c.customer_id, c.name, c.region, c.segment;
