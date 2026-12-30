"""Create sample data for a fictional barn-equipment manufacturer.

Everything here is made up. A few patterns are planted on purpose, so the
analysis can be checked against a known answer (see README, "Planted patterns").
Uses only the Python standard library. Same seed, same data.
"""
import csv
import random
from datetime import date, timedelta
from pathlib import Path

random.seed(27)
OUT = Path(__file__).parent / "data" / "raw"
START, END = date(2024, 12, 1), date(2026, 11, 30)

# id, sku, name, category, unit_cost, list_price, lead_days, reorder_point, lot, start_stock, order_qty, popularity
PRODUCTS = [
    (1, "HM-100", "Heat mat, single", "Heating", 62, 139, 12, 390, 500, 800, (6, 30), 10),
    (2, "HM-200", "Heat mat, double", "Heating", 104, 229, 14, 330, 230, 760, (4, 24), 10),
    (3, "HC-010", "Heat mat controller", "Heating", 88, 215, 12, 130, 160, 260, (1, 6), 7),
    (4, "RH-300", "Radiant heater", "Heating", 131, 298, 15, 110, 130, 220, (1, 8), 4),
    (5, "LT-400", "LED barn light, 4 ft", "Lighting", 41, 96, 10, 520, 700, 1100, (10, 40), 8),
    (6, "LT-020", "LED dimmer", "Lighting", 57, 138, 10, 100, 130, 220, (1, 5), 5),
    (7, "CP-500", "Cooling pad", "Cooling", 142, 335, 20, 70, 130, 210, (2, 14), 3),
    (8, "CU-050", "Cooling pump unit", "Cooling", 236, 545, 18, 34, 40, 70, (1, 3), 2),
]
HEAT = {12: 1.35, 1: 1.3, 2: 1.15, 3: 1.0, 4: .9, 5: .75, 6: .65, 7: .7, 8: .9, 9: 1.15, 10: 1.3, 11: 1.35}
COOL = {12: .3, 1: .4, 2: .8, 3: 1.5, 4: 2.2, 5: 2.5, 6: 2.0, 7: 1.3, 8: .7, 9: .4, 10: .3, 11: .3}
REGIONS = [("Manitoba", 30), ("Saskatchewan", 14), ("Alberta", 14), ("Ontario", 22), ("Quebec", 16), ("US Midwest", 24)]
SEGMENTS = [("Dealer", 35), ("Farm", 65)]
A = "Cedar Willow Stone Prairie River Maple North Clear Birch Fox Elm Sunrise Pine Rolling Blue Oak Red Long Silver Meadow".split()
B = ["Creek", "Ridge", "Valley", "Lake", "Hill", "Field"]
KIND = {"Dealer": ["Farm Supply", "Ag Equipment", "Barn Systems"], "Farm": ["Farms", "Pork", "Colony", "Hog Farms"]}


def pick(pairs):
    return random.choices([p[0] for p in pairs], [p[1] for p in pairs])[0]


def bad_batch(pid, d):
    """Planted: a faulty heating element used in double mats started Feb to Apr 2026."""
    return pid == 2 and date(2026, 2, 1) <= d <= date(2026, 4, 30)


def write(name, header, rows):
    with open(OUT / f"{name}.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(header)
        w.writerows(rows)


names, customers = set(), []
while len(customers) < 120:
    seg = pick(SEGMENTS)
    n = f"{random.choice(A)} {random.choice(B)} {random.choice(KIND[seg])}"
    if n not in names:
        names.add(n)
        customers.append([len(customers) + 1, n, pick(REGIONS), seg])
weight = {c[0]: random.lognormvariate(0, .7) * (2.2 if c[3] == "Dealer" else 1) for c in customers}

stock = {p[0]: p[9] for p in PRODUCTS}
orders, lines, work, inventory, claims = [], [], [], [], []
queue, wip = [], []
lots = [[760, False]]      # double mats in stock, oldest first: [units, faulty]
faulty = {}                 # order line -> faulty units shipped
d = START
while d <= END:
    # 1. finished work orders go into stock
    for w in [w for w in wip if w[3] == d]:
        stock[w[1]] += w[5]
        if w[1] == 2:
            lots.append([w[5], bad_batch(2, w[2])])
        wip.remove(w)
    if d.weekday() < 5:
        # 2. ship complete orders, oldest first
        for o in list(queue):
            need = o["lines"]
            if d >= o["ready"] and all(stock[l[2]] >= l[3] for l in need):
                for l in need:
                    stock[l[2]] -= l[3]
                    left = l[3] if l[2] == 2 else 0
                    while left:
                        take = min(left, lots[0][0])
                        lots[0][0] -= take
                        left -= take
                        faulty[l[0]] = faulty.get(l[0], 0) + (take if lots[0][1] else 0)
                        if not lots[0][0]:
                            lots.pop(0)
                o["shipped"] = d
                queue.remove(o)
        # 3. new orders
        growth = 1 + .10 * (d - START).days / 730
        for _ in range(int(random.gauss(4.6, 1.5) * growth + .5)):
            cid = random.choices(list(weight), list(weight.values()))[0]
            w = [p[11] * (HEAT if p[3] == "Heating" else COOL if p[3] == "Cooling" else {}).get(d.month, 1) for p in PRODUCTS]
            chosen = {p[0]: p for p in random.choices(PRODUCTS, w, k=random.choice([1, 1, 2, 2, 3]))}
            o = {"id": 10001 + len(orders), "cust": cid, "date": d, "promised": d + timedelta(days=random.choice([7, 10, 10, 14])), "shipped": None, "lines": [],
                 "ready": d + timedelta(days=random.choices([1, 2, 3, 5, 7, 9, 12], [18, 26, 22, 16, 10, 5, 3])[0])}
            for p in chosen.values():
                price = round(p[5] * random.choice([1, 1, .95, .9]), 2)
                l = [50001 + len(lines), o["id"], p[0], random.randint(*p[10]), price]
                lines.append(l)
                o["lines"].append(l)
            orders.append(o)
            queue.append(o)
        # 4. replan: start a work order when stock position falls below the reorder point
        for p in PRODUCTS:
            pid = p[0]
            short = sum(l[3] for o in queue for l in o["lines"] if l[2] == pid)
            position = stock[pid] + sum(w[4] for w in wip if w[1] == pid) - short
            while position < p[7]:
                rate = random.uniform(.11, .17) if bad_batch(pid, d) else random.uniform(.012, .042)
                qty = p[8]
                scrap = round(qty * rate)
                lead = p[6] + random.randint(-2, 4) + (12 if bad_batch(pid, d) else 0)
                reason = "Heating element" if bad_batch(pid, d) and random.random() < .85 else random.choice(["Surface defect", "Wiring", "Assembly", "Test failure"])
                w = [80001 + len(work), pid, d, d + timedelta(days=lead), qty, qty - scrap, scrap, reason]
                work.append(w)
                wip.append(w)
                position += qty
    # 5. end-of-day snapshot
    for p in PRODUCTS:
        waiting = sum(l[3] for o in queue for l in o["lines"] if l[2] == p[0])
        inventory.append([d, p[0], stock[p[0]], waiting])
    d += timedelta(days=1)

for o in orders:
    if o["shipped"]:
        for l in o["lines"]:
            for unit in range(l[3]):
                bad = unit < faulty.get(l[0], 0)
                if random.random() < (.13 if bad else .011):
                    when = o["shipped"] + timedelta(days=int(random.triangular(5, 330, 70)))
                    if when <= END:
                        why = "No heat" if bad and random.random() < .8 else random.choice(["No heat", "Cord damage", "Surface wear", "Controller fault", "Shipping damage"])
                        claims.append([90001 + len(claims), l[0], when, why, round(next(p for p in PRODUCTS if p[0] == l[2])[4] * random.uniform(1.0, 1.5), 2)])

# --- Planted data errors, like those found in real exports ---
dups = random.sample(customers, 6)
for i, c in enumerate(dups):
    customers.append([121 + i, random.choice([c[1].upper(), c[1] + " ", c[1].replace(" ", "  ") + "."]), c[2], c[3]])
    for o in [o for o in orders if o["cust"] == c[0]][::3]:
        o["cust"] = 121 + i
shipped = [o for o in orders if o["shipped"]]
pickd = random.sample(shipped, 43)
for o in pickd[:18]:
    o["promised"] = None
for o in pickd[18:]:
    o["shipped"] = o["date"] - timedelta(days=random.randint(1, 20))
lines += [list(l) for l in random.sample(lines, 9)]
for w in random.sample([w for w in work if w[6] > 0 and w[3] <= END], 4):
    w[6] = -w[6]

finished = [w for w in work if w[3] <= END]
write("customers", ["customer_id", "name", "region", "segment"], customers)
write("products", ["product_id", "sku", "name", "category", "unit_cost", "list_price", "lead_days", "reorder_point"], [p[:8] for p in PRODUCTS])
write("sales_orders", ["order_id", "customer_id", "order_date", "promised_date", "shipped_date"], [[o["id"], o["cust"], o["date"], o["promised"], o["shipped"]] for o in orders])
write("sales_order_lines", ["line_id", "order_id", "product_id", "quantity", "unit_price"], lines)
write("work_orders", ["work_order_id", "product_id", "start_date", "finish_date", "qty_planned", "qty_good", "qty_scrap", "scrap_reason"], finished)
write("inventory_daily", ["snapshot_date", "product_id", "on_hand", "waiting_qty"], inventory)
write("warranty_claims", ["claim_id", "line_id", "claim_date", "reason", "cost"], claims)
print({k: len(v) for k, v in dict(customers=customers, orders=orders, lines=lines, work=finished, inventory=inventory, claims=claims).items()})
