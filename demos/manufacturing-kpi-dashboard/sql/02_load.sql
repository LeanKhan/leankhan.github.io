-- Run with psql from the project folder.
\copy raw.customers FROM 'data/raw/customers.csv' CSV HEADER
\copy raw.products FROM 'data/raw/products.csv' CSV HEADER
\copy raw.sales_orders FROM 'data/raw/sales_orders.csv' CSV HEADER
\copy raw.sales_order_lines FROM 'data/raw/sales_order_lines.csv' CSV HEADER
\copy raw.work_orders FROM 'data/raw/work_orders.csv' CSV HEADER
\copy raw.inventory_daily FROM 'data/raw/inventory_daily.csv' CSV HEADER
\copy raw.warranty_claims FROM 'data/raw/warranty_claims.csv' CSV HEADER
