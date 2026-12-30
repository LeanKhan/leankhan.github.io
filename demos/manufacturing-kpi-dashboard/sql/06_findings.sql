-- Queries behind the findings in the case study.
\echo 'A. Double heat mat: normal months against units shipped Mar to May 2026'
SELECT CASE WHEN month BETWEEN '2026-03-01' AND '2026-05-01' THEN 'Mar-May 2026' ELSE 'Other months' END AS shipped,
       sum(units) AS units, sum(claims) AS claims, round(100.0 * sum(claims) / sum(units), 2) AS claim_pct
FROM kpi.warranty_monthly WHERE product_id = 2 GROUP BY 1;

\echo 'B. Same product: scrap by work order, 2026 (which month did scrap jump?)'
SELECT date_trunc('month', finish_date)::date AS month, count(*) AS work_orders, sum(qty_scrap) AS scrap,
       round(100.0 * sum(qty_scrap) / sum(qty_good + qty_scrap), 1) AS scrap_pct,
       mode() WITHIN GROUP (ORDER BY scrap_reason) AS main_reason, min(finish_date) AS first_finish
FROM clean.work_orders WHERE product_id = 2 AND finish_date >= '2025-11-01' AND qty_scrap IS NOT NULL GROUP BY 1 ORDER BY 1;

\echo 'C. Double heat mat claims received, by month the claim arrived'
SELECT date_trunc('month', claim_date)::date AS month, count(*) AS claims, sum(cost) AS cost
FROM clean.warranty_claims JOIN clean.sales_order_lines USING (line_id)
WHERE product_id = 2 AND claim_date >= '2025-11-01' GROUP BY 1 ORDER BY 1;

\echo 'D. All claims so far on double mats shipped Mar to May 2026'
SELECT count(*) AS claims, sum(cost) AS cost, count(*) FILTER (WHERE reason = 'No heat') AS no_heat
FROM clean.warranty_claims JOIN clean.sales_order_lines l USING (line_id) JOIN clean.sales_orders o USING (order_id)
WHERE product_id = 2 AND shipped_date BETWEEN '2026-03-01' AND '2026-05-31';

\echo 'E. Cooling pads: demand in any 20 days (the usual lead time) against the reorder point'
WITH days AS (
    SELECT snapshot_date AS d,
           coalesce((SELECT sum(l.quantity) FROM clean.sales_order_lines l JOIN clean.sales_orders o USING (order_id)
                     WHERE l.product_id = 7 AND o.order_date > i.snapshot_date - 20 AND o.order_date <= i.snapshot_date), 0) AS demand_20d
    FROM clean.inventory_daily i WHERE product_id = 7
)
SELECT CASE WHEN extract(month FROM d) BETWEEN 3 AND 8 THEN 'Mar-Aug' ELSE 'Sep-Feb' END AS season,
       round(avg(demand_20d)) AS average, percentile_disc(.95) WITHIN GROUP (ORDER BY demand_20d) AS p95,
       (SELECT reorder_point FROM clean.products WHERE product_id = 7) AS reorder_point
FROM days GROUP BY 1;

\echo 'F. On-time delivery with and without a cooling pad on the order, Mar to Aug'
SELECT EXISTS (SELECT 1 FROM clean.sales_order_lines l WHERE l.order_id = d.order_id AND product_id = 7) AS has_cooling_pad,
       count(*) AS orders, count(*) FILTER (WHERE NOT on_time) AS late, round(100.0 * count(*) FILTER (WHERE on_time) / count(*), 1) AS on_time_pct
FROM kpi.order_delivery d WHERE extract(month FROM promised_date) BETWEEN 3 AND 8 GROUP BY 1;

\echo 'G. Totals'
SELECT (SELECT count(*) FROM kpi.order_delivery) AS orders_due,
       (SELECT round(100.0 * count(*) FILTER (WHERE on_time) / count(*), 1) FROM kpi.order_delivery) AS on_time_pct,
       (SELECT round(100.0 * count(*) FILTER (WHERE on_time) / count(*), 1) FROM kpi.order_delivery WHERE promised_date > '2025-11-30') AS on_time_last_12m,
       (SELECT count(*) FROM kpi.order_delivery WHERE NOT on_time) AS late,
       (SELECT count(DISTINCT order_id) FROM kpi.late_causes) AS late_with_shortage,
       (SELECT round(100.0 * sum(qty_scrap) / sum(qty_good + qty_scrap), 2) FROM clean.work_orders WHERE qty_scrap IS NOT NULL) AS scrap_pct,
       (SELECT round(100.0 * sum(short_days) / sum(days), 2) FROM kpi.stockout_monthly) AS short_pct,
       (SELECT round(100.0 * sum(claims) / sum(units), 2) FROM kpi.warranty_monthly) AS claim_pct;

\echo 'H. The mistake the 180-day rule prevents: claims to date by ship month, double mats'
SELECT date_trunc('month', shipped_date)::date AS shipped, sum(quantity) AS units,
       sum((SELECT count(*) FROM clean.warranty_claims c WHERE c.line_id = l.line_id)) AS claims_so_far
FROM clean.sales_order_lines l JOIN clean.sales_orders USING (order_id)
WHERE product_id = 2 AND shipped_date >= '2026-02-01' GROUP BY 1 ORDER BY 1;
