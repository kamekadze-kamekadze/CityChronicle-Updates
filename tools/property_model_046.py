"""Read-only housing model for CityChronicle 0.4.6/0.4.6.1; no game or balance changes."""
import argparse
import csv
import json
import re
import sys
from pathlib import Path

from economy_model_0451 import HORIZONS, SCENARIOS, constant, simulate

SRC = Path(__file__).resolve().parents[1] / "src"


def source(name):
    return (SRC / (name + ".gd")).read_text(encoding="utf-8")


def mapping(name, key):
    return re.search(rf"(?m)^const {key}\s*=\s*(\{{.*\}})\s*$", source(name))[1]


def prices(name, key):
    return dict((k, int(v)) for k, v in re.findall(r'"(\w+)":\s*\["[^"]+",\s*(\d+),', mapping(name, key)))


def housing_budget():
    area = 5 * 5
    roof = json.loads(mapping("property_market", "PRICES"))["roof"]
    land = constant(source("property_market"), "LAND")
    shell = land + area * constant(source("lots"), "UNIT")
    supplies = prices("supplies", "GOODS")
    items = json.loads(mapping("interior", "PRICES")) | prices("interior", "ITEMS")
    finish = sum(supplies[k] * n for k, n in {"wall": 3, "door": 1, "window": 2, "paint": 20, "wood": area}.items())
    furniture = sum(items[k] for k in ("bed", "shower", "wc", "stove", "fridge", "chair", "pc"))
    return dict(land=land, area=area, shell=shell, roof=roof, finish=finish, furniture=furniture,
                reference=shell + roof + finish + furniture)


def hypothetical_finance(price):
    """Replicate the read-only calculator constants and integer rounding."""
    rules = source("mortgage_046")
    basis = constant(rules, "BASIS")
    fraction = constant(rules, "PREVIEW_DOWN_PAYMENT_BPS")
    rate = constant(rules, "PREVIEW_MONTHLY_RATE_BPS")
    down = (price * fraction + basis - 1) // basis
    principal = price - down
    months = min(principal, constant(rules, "PREVIEW_MONTHS"))
    remaining = principal
    payments = []
    balances = [principal]
    fee = 0
    if months:
        stripe, extra = divmod(principal, months)
        for i in range(months):
            interest = (remaining * rate + basis // 2) // basis
            fee += interest
            capital = stripe + (i < extra)
            remaining -= capital
            payments.append(capital + interest)
            balances.append(remaining)
    return dict(status="preview_only", price=price, down=down, principal=principal, fee=fee,
                rate_basis_points_per_month=rate, payments=payments, balances=balances,
                total_paid=down + sum(payments))


def snapshots(budget, finance):
    for scenario in SCENARIOS:
        for row in simulate(scenario):
            free = max(0, row["cash"] - row["reserve"] - row["debt"] - row["family_due"])
            yield dict(scenario=scenario, days=row["days"], cash=row["cash"], reserve=row["reserve"],
                       debt=row["debt"], family_due=row["family_due"], available=free,
                       land_gap=max(0, budget["land"] - free), shell_gap=max(0, budget["shell"] - free),
                       reference_gap=max(0, budget["reference"] - free),
                       hypothetical_down_gap=max(0, finance["down"] - free))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--test", action="store_true")
    parser.add_argument("--json", action="store_true")
    args = parser.parse_args()
    budget = housing_budget()
    finance = hypothetical_finance(budget["reference"])
    rows = list(snapshots(budget, finance))
    if args.test:
        assert budget == dict(land=8000, area=25, shell=33000, roof=2500, finish=5365, furniture=7580, reference=48445)
        assert finance["total_paid"] == finance["price"] + finance["fee"]
        assert finance["balances"][-1] == 0
        assert hypothetical_finance(28000)["total_paid"] == 35459
        assert (finance["down"], finance["principal"], len(finance["payments"])) == (4845, 43600, 36)
        assert (finance["payments"][0], finance["payments"][-1], finance["fee"], finance["total_paid"]) == (
            1910, 1230, 12906, 61351,
        )
        assert finance["status"] == "preview_only"
        assert len(rows) == 48
        assert all(tuple(r["days"] for r in rows if r["scenario"] == s) == HORIZONS for s in SCENARIOS)
        assert all(r["land_gap"] > 0 for r in rows if r["scenario"] in ("beginner", "unemployed"))
        print("PASS property_model_046 (48 snapshots; mortgage inactive)")
    elif args.json:
        print(json.dumps(dict(budget=budget, mortgage_example=finance, snapshots=rows), ensure_ascii=False, indent=2))
    else:
        writer = csv.DictWriter(sys.stdout, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


if __name__ == "__main__":
    main()
