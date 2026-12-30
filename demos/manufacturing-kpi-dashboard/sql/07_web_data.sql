-- One JSON object holding only the totals the web page shows.
SELECT json_build_object(
 'products', (SELECT json_agg(json_build_object('id', product_id, 'name', name) ORDER BY product_id) FROM clean.products),
 'onTime', (SELECT json_agg(json_build_array(to_char(month, 'YYYY-MM'), orders_due, on_time) ORDER BY month) FROM kpi.on_time_monthly),
 'short', (SELECT json_agg(json_build_array(to_char(month, 'YYYY-MM'), product_id, days, short_days) ORDER BY month, product_id) FROM kpi.stockout_monthly),
 'scrap', (SELECT json_agg(json_build_array(to_char(month, 'YYYY-MM'), product_id, made, scrap) ORDER BY month, product_id) FROM kpi.scrap_monthly),
 'claims', (SELECT json_agg(json_build_array(to_char(month, 'YYYY-MM'), product_id, units, claims) ORDER BY month, product_id) FROM kpi.warranty_monthly),
 'arrived', (SELECT json_agg(json_build_array(m, n) ORDER BY m) FROM (
     SELECT to_char(claim_date, 'YYYY-MM') AS m, count(*) AS n
     FROM clean.warranty_claims JOIN clean.sales_order_lines USING (line_id) WHERE product_id = 2 GROUP BY 1) x),
 'quality', (SELECT json_agg(json_build_array(problem, rows_found, action)) FROM kpi.data_quality)
);
