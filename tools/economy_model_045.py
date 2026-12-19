"""Deterministic what-if model; does not change or run the game."""
import argparse
import csv
from dataclasses import dataclass
import json
from pathlib import Path
import sys

PRICES = json.loads((Path(__file__).resolve().parents[1] / "src/prices.json").read_text())
HORIZONS = (7, 30, 90, 365)
STUDIO = PRICES["estate"]["north"][0] * PRICES["estate"]["months"]
SHOP_SEED = STUDIO * 2  # assumption; no matching commercial building in baseline
RENT = PRICES["estate"]["north"][0]
FOOD = PRICES["bread"]
START = PRICES["start"][-1]
PAY = PRICES["pay"]


@dataclass(frozen=True)
class Scenario:
    name: str
    wage: int = 0
    food: int = FOOD
    rent: int = 0
    rental_income: int = 0
    loan: int = 0
    gross_business: int = 0
    business_cost: int = 0
    deposit: int = 0


SCENARIOS = (
    Scenario("beginner", 100),
    Scenario("regular", PAY, deposit=500),
    Scenario("specialist", 325 + PAY),
    Scenario("unemployed"),
    Scenario("family_children", PAY, FOOD * 3),
    Scenario("tenant", PAY, rent=RENT),
    Scenario("owner", PAY, rental_income=RENT),
    Scenario("borrower", PAY, loan=4000),
    Scenario("entrepreneur", gross_business=2100, business_cost=1250),
)


def simulate(scenario):
    s = scenario
    cash, deposit, debt = START - s.deposit, s.deposit, s.loan
    income = expenses = unmet = delinquent = interest = loan_paid = required = 0
    housing_day = business_day = None
    # Loan funds are immediately spent on a purchase; opening capital balances.
    income += s.loan
    expenses += s.loan
    required += s.loan
    for day in range(1, max(HORIZONS) + 1):
        workday = (day - 1) % 7 < 5
        # Only model one existing seven-payment lease, not automatic renewals.
        revenue = (s.wage + s.gross_business if workday else 0) + (
            s.rental_income if day <= 7 else 0
        )
        cash += revenue
        income += revenue
        if day % 30 == 0:
            # Hypothetical deposit, simple 1% of principal per 30 days.
            amount = s.deposit // 100
            deposit += amount
            interest += amount
            income += amount
            if s.loan and debt > 0:
                # Four contractual installments; fixed 4% total, no compounding.
                if day == 30:
                    debt += (s.loan * 4) // 100
                installment = (s.loan + s.loan * 4 // 100 + 3) // 4
                delinquent = min(debt, delinquent + (installment if day <= 120 else 0))
        due = s.food + s.rent + (s.business_cost if workday else 0)
        required += due
        spent = min(cash, due)
        cash -= spent
        expenses += spent
        unmet += due - spent
        if delinquent:
            paid = min(cash, delinquent)
            cash -= paid
            debt -= paid
            delinquent -= paid
            loan_paid += paid
            expenses += paid
        available = cash + deposit - debt
        if available >= STUDIO and housing_day is None:
            housing_day = day
        if available >= SHOP_SEED and business_day is None:
            business_day = day
        assert cash >= 0 and debt >= delinquent >= 0 and available == cash + deposit - debt
        assert START + income - expenses == cash + deposit
        if day in HORIZONS:
            yield dict(scenario=s.name, days=day, income=income, paid=expenses,
                       planned_operating=required, unmet=unmet,
                       cash=cash, deposit=deposit, debt=debt, arrears=delinquent,
                       interest=interest, loan_paid=loan_paid, net=available,
                       studio_day=housing_day, business_day=business_day)


def self_test():
    rows = {s.name: list(simulate(s)) for s in SCENARIOS}
    assert STUDIO == 7800 and RENT == 650
    assert all(tuple(row["days"] for row in group) == HORIZONS for group in rows.values())
    assert rows["beginner"][0]["income"] == 5 * 100
    assert rows["tenant"][-1]["cash"] < rows["regular"][-1]["cash"]
    assert rows["borrower"][-1]["debt"] == 0
    assert rows["borrower"][-1]["loan_paid"] == 4160
    assert rows["regular"][-1]["interest"] == 12 * 5
    assert rows["owner"][0]["income"] == 5 * PAY + 7 * RENT
    assert rows["unemployed"][-1]["cash"] == 0
    assert rows["unemployed"][-1]["unmet"] == 365 * FOOD - START


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--test", action="store_true", help="run assertions without CSV")
    args = parser.parse_args()
    self_test()
    if args.test:
        print("PASS economy_model_045")
        return
    rows = [row for scenario in SCENARIOS for row in simulate(scenario)]
    writer = csv.DictWriter(sys.stdout, fieldnames=list(rows[0]))
    writer.writeheader()
    writer.writerows(rows)


if __name__ == "__main__":
    main()
