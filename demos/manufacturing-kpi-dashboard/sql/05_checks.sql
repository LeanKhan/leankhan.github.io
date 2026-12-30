-- Every check should return pass = t. The expected counts were planted by generate_data.py.
SELECT problem AS check, rows_found AS found, expected, rows_found = expected AS pass
FROM kpi.data_quality JOIN (VALUES
    ('Customer entered twice', 6), ('Order line repeated', 9), ('Shipped before it was ordered', 25),
    ('No promised date', 18), ('Negative scrap quantity', 4)) e(problem, expected) USING (problem)
UNION ALL
SELECT 'All orders kept', (SELECT count(*) FROM clean.sales_orders), (SELECT count(*) FROM raw.sales_orders),
       (SELECT count(*) FROM clean.sales_orders) = (SELECT count(*) FROM raw.sales_orders)
UNION ALL
SELECT 'Monthly on-time adds up to all orders due', (SELECT sum(orders_due) FROM kpi.on_time_monthly), (SELECT count(*) FROM kpi.order_delivery),
       (SELECT sum(orders_due) FROM kpi.on_time_monthly) = (SELECT count(*) FROM kpi.order_delivery)
UNION ALL
SELECT 'One stock snapshot per product per day', (SELECT count(*) FROM clean.inventory_daily),
       (SELECT (max(snapshot_date) - min(snapshot_date) + 1) * 8 FROM clean.inventory_daily),
       (SELECT count(*) FROM clean.inventory_daily) = (SELECT (max(snapshot_date) - min(snapshot_date) + 1) * 8 FROM clean.inventory_daily);
