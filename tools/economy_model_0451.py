"""Source-driven scenario replay for CityChronicle 0.4.5.x; all amounts are integer rubles."""
import csv
import json
from pathlib import Path
import re
import sys

SRC = Path(__file__).resolve().parents[1] / "src"
PRICES = json.loads((SRC / "prices.json").read_text())
BANK, CAREER, BUSINESS, RESIDENTS, FAMILY, COMMUNITY = [
    (SRC / (name + ".gd")).read_text() for name in (
        "bank_045", "career_045", "business_045", "residents", "household", "community"
    )
]


def number(source, pattern):
    return int(re.search(pattern, source)[1])


def constant(source, name):
    return number(source, rf"^const {name}\s*:?=\s*(\d+)\s*$".replace("^", "(?m)^", 1))


JOBS = {k: int(v) for k, v in re.findall(r'"(\w+)":\s*\{"name":[^\n]+?"base":\s*(\d+)', CAREER)}
JOBS["barista"] = PRICES["pay"]
START = PRICES["start"][-1]
FOOD = PRICES["bread"]
RENT = min(PRICES["estate"]["north"] + PRICES["estate"]["center"])
STUDIO = RENT * PRICES["estate"]["months"]
TERM = constant(BANK, "TERM_DAYS")
DEPOSIT_MAX = constant(BANK, "MAX_AMOUNT")
DEPOSIT_MIN = constant(BANK, "MIN_DEPOSIT")
DP = constant(BANK, "DEPOSIT_PERCENT")
LOAN_MAX = constant(BANK, "MAX_LOAN")
LOAN_MIN = constant(BANK, "MIN_LOAN")
LOAN_RESERVE = constant(BANK, "MIN_CASH_RESERVE")
LP = constant(BANK, "LOAN_PERCENT")
LICENSE = constant(BUSINESS, "LICENSE")
STOCK = constant(BUSINESS, "STOCK_COST")
SALES = constant(BUSINESS, "SOLO_SALES")
STAFF_SALES = constant(BUSINESS, "STAFFED_SALES")
STAFF_PAY = constant(BUSINESS, "STAFF_PAY")
NPC = constant(RESIDENTS, "COUNT")
COURSE = constant(CAREER, "COURSE_COST")
COURSE_TIME = constant(CAREER, "COURSE_TIME")
TIMELY_XP = number(CAREER, r'c\.active\.late else (\d+)')
RANK_BONUS = number(CAREER, r'return base \+ (\d+) \* level')
RANK_STEP = number(CAREER, r'mini\(4, xp / (\d+)\)')
LEGACY_PAY = number(COMMUNITY, r'var pay = (\d+) \+')
UTILITIES = number(FAMILY, r'h\.due \+= (\d+) \*')
FUND_STEP = number(FAMILY, r'h\.fund \+= (\d+)')
HORIZONS = (7, 30, 90, 365)
SCENARIOS = tuple(JOBS) + ("beginner", "unemployed", "family", "tenant", "deposit", "borrower", "business")


def cafe_revenue(day, staffed=False):
    # Single license. At 828 all residents are in the 760+shift break, before 840+shift.
    # Odd residents are at the café. The game truncates the quotient towards zero.
    pct = 0 if day == 0 else max(-10, min(10, int((NPC // 2 - 40) / 4)))
    return ((STAFF_SALES if staffed else SALES) * (100 + pct)) // 100


def simulate(scenario):
    cash = START
    reserve = 3 * FOOD
    balance = fund = principal = debt = xp = rank = 0
    fees = interest = salary = income = paid = unmet = bills = business_profit = loan_paid = 0
    opened = trained = owned_counter = False
    deposit_due = loan_due = studio_day = safe_studio_day = None
    rent_day = None
    job = scenario if scenario in JOBS else (None if scenario in {"unemployed", "beginner"} else "barista")
    for d in range(max(HORIZONS)):
        day = d + 1
        if d % 7 < 5:
            wage = JOBS[job] + RANK_BONUS * rank if job else LEGACY_PAY if scenario == "beginner" else 0
            salary += wage
            cash += wage
            income += wage
            if job:
                xp = min(100, xp + TIMELY_XP)
                if not trained and xp >= TIMELY_XP and cash >= COURSE + FOOD + reserve:
                    # Player starts immediately after morning shift and actively graduates after COURSE_TIME.
                    assert COURSE_TIME < 1440 - 480 - 15
                    cash -= COURSE
                    paid += COURSE
                    trained = True
                rank = min(4 if trained else 1, xp // RANK_STEP)

        if scenario == "tenant" and day == 1 and cash >= RENT:
            cash -= RENT
            paid += RENT
            rent_day = day
        food = FOOD * (3 if scenario == "family" else 1)
        served = min(cash // FOOD * FOOD, food)
        cash -= served
        paid += served
        unmet += food - served

        if scenario == "family":
            # Existing household housing assumed, without assigning its purchase as an initial cash expense.
            bills += UTILITIES if d > 0 else 0
            while cash >= reserve + FUND_STEP and fund < bills + 5000:
                cash -= FUND_STEP
                fund += FUND_STEP
            if 0 < bills <= fund:
                fund -= bills
                paid += bills
                bills = 0

        if scenario == "deposit":
            if principal and d >= deposit_due:
                gain = principal * DP // 100
                cash += principal + gain
                income += gain
                interest += gain
                principal = 0
            if not opened and cash >= 500 + reserve:
                assert DEPOSIT_MIN <= 500 <= DEPOSIT_MAX
                principal = 500
                cash -= principal
                deposit_due = d + TERM
                opened = True

        if scenario == "borrower":
            if not opened and cash >= LOAN_RESERVE:
                assert LOAN_MIN <= LOAN_MAX
                # One purchase for the same amount, then voluntary full repayment when affordable.
                fees = (LOAN_MAX * LP + 99) // 100
                cash += LOAN_MAX
                debt = LOAN_MAX + fees
                cash -= LOAN_MAX
                paid += LOAN_MAX
                loan_due = d + TERM
                opened = True
            elif debt and cash >= debt + reserve:
                cash -= debt
                loan_paid += debt
                paid += debt
                debt = 0

        if scenario == "business":
            if not owned_counter and cash >= LICENSE + STOCK + reserve:
                cash -= LICENSE
                paid += LICENSE
                business_profit -= LICENSE
                owned_counter = True
            if owned_counter and cash >= STOCK + reserve:
                gross = cafe_revenue(d)
                cash += gross - STOCK
                income += gross
                paid += STOCK
                business_profit += gross - STOCK

        if studio_day is None and cash >= STUDIO:
            studio_day = day
        if safe_studio_day is None and cash >= STUDIO + reserve + debt + bills:
            safe_studio_day = day
        # Loans affect cash, not income. Include cumulative borrowed principal in reconciliation.
        borrowed = LOAN_MAX if scenario == "borrower" and opened else 0
        assert START + income + borrowed - paid == cash + principal + fund + balance
        if day in HORIZONS:
            yield dict(scenario=scenario, days=day, salary=salary, income=income, paid=paid,
                       cash=cash, reserve=reserve, deposit=principal, debt=debt, interest=interest,
                       loan_fee=fees, loan_paid=loan_paid, overdue=int(bool(debt and loan_due is not None and d > loan_due)),
                       family_fund=fund, family_due=bills, business_profit=business_profit,
                       unmet_food=unmet, studio_day=studio_day, safe_studio_day=safe_studio_day,
                       entry_rent_day=rent_day, rank=rank, xp=xp)


def self_test():
    assert len(JOBS) == 5
    assert (STUDIO, RENT, DP, LP, TERM) == (7800, 650, 2, 5, 7)
    assert cafe_revenue(0) == 750 and cafe_revenue(1) == 825
    assert cafe_revenue(1, True) - STOCK - STAFF_PAY == 295
    table = {s: list(simulate(s)) for s in SCENARIOS}
    assert all([r["days"] for r in rows] == list(HORIZONS) for rows in table.values())
    assert table["beginner"][0]["salary"] == 500
    assert table["beginner"][-1]["studio_day"] is None
    assert table["deposit"][0]["interest"] == 0 and table["deposit"][1]["interest"] == 10
    assert table["borrower"][-1]["loan_paid"] == 3150 and table["borrower"][-1]["debt"] == 0
    assert table["tenant"][-1]["entry_rent_day"] == 1
    assert table["family"][-1]["family_fund"] == 5000
    return table


if __name__ == "__main__":
    groups = self_test()
    if "--test" in sys.argv:
        print("PASS economy_model_0451")
    else:
        rows = [row for group in groups.values() for row in group]
        writer = csv.DictWriter(sys.stdout, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
