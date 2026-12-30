# Manufacturing KPI dashboard

On-time delivery, stock-outs, scrap and warranty claims for a **fictional** barn-equipment manufacturer. All data is made up.

## What it found

1. **Scrap warned of a warranty problem four months early.** Scrap on double heat mats jumped to 13% in March 2026. Claims on those mats peaked in July.
2. **Cooling pads run out every summer.** The reorder point (70) is below normal demand during the time it takes to make more (111 units in season).
3. **Most late orders are not a stock problem.** Of 118 late orders, 88 had stock on the due date.

## What is here

| Folder | Contents |
|---|---|
| `generate_data.py` | Makes the sample data. Standard library only, same result every run |
| `sql/` | Schema, load, cleaning, KPI views, checks and findings, in run order |
| `data/raw`, `data/clean` | The data before and after cleaning |
| `web/index.html` | The case study page |
| `powerbi/BarnKPI.pbip` | Power BI project that uses the clean files |

## Run it

Needs Python 3 and PostgreSQL. Set `PGHOST`, `PGUSER` and `PGPASSWORD` if yours need them.

```bash
bash run.sh
```

It creates a database called `barn_kpi`, and **drops and rebuilds** the `raw`, `clean` and `kpi` schemas inside it. Every row of the check table should show `t`.

## Open the Power BI version

These files pass Microsoft's format checks but haven't been opened in Power BI Desktop yet.

1. Open `powerbi/BarnKPI.pbip` in Power BI Desktop.
2. Go to **Transform data > Edit parameters** and set `DataFolder` to the full path of `data/clean`.
3. Refresh, then check these totals against the SQL:

| KPI, whole period | Expected |
|---|---|
| On-time delivery | 95.2% |
| Days short % | 3.1% |
| Scrap rate | 2.8% |
| Warranty claim rate | 1.1% |

## KPI definitions

- **On-time delivery:** orders due in the month that shipped on or before the promised date. A late order that is still open counts as a miss.
- **Days short:** days when waiting orders needed more units than were in stock at the end of the day.
- **Scrap rate:** scrapped units divided by all units made, by the month the work order finished.
- **Warranty claim rate:** units claimed within 180 days of shipping, divided by units shipped. Ship months without a full 180 days are left out, because recent months would always look better than they are.

## Planted patterns

These were built into the data so the analysis could be tested against a known answer.

- A faulty heating element in double heat mats made from February to April 2026.
- A cooling pad reorder point that is too low for the season.
- Errors: 6 duplicate customers, 9 repeated order lines, 25 orders shipped before they were ordered, 18 missing promised dates, 4 negative scrap counts.

Built with AI assistance (Claude).
