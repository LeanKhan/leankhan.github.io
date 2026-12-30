#!/usr/bin/env bash
# Rebuild everything: sample data -> PostgreSQL -> checks -> clean CSV files.
# Needs Python 3 and psql. Set PGHOST / PGUSER / PGPASSWORD first if needed.
set -euo pipefail
cd "$(dirname "$0")"
DB="${DB:-barn_kpi}"
python generate_data.py
createdb "$DB" 2>/dev/null || true
for f in sql/0[1-5]*.sql; do psql -d "$DB" -q -v ON_ERROR_STOP=1 -f "$f"; done
for t in customers products sales_orders sales_order_lines work_orders inventory_daily warranty_claims; do
  psql -d "$DB" -q -c "\copy (SELECT * FROM clean.$t ORDER BY 1, 2) TO 'data/clean/$t.csv' CSV HEADER"
done
# Put the KPI totals into the web page
psql -d "$DB" -q -t -A -f sql/07_web_data.sql > web/data.json
python - <<'PY'
from pathlib import Path
t = Path("web/template.html").read_text(encoding="utf-8")
d = Path("web/data.json").read_text(encoding="utf-8").strip().replace("<", "\\u003c")
Path("web/index.html").write_text(t.replace("/*DATA*/", d), encoding="utf-8", newline="\n")
PY
