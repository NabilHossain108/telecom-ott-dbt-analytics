#!/usr/bin/env python3
"""Generate 100% synthetic telecom + OTT telemetry, billing, and forecast seeds."""

import csv
from datetime import date, datetime, timedelta
import json
import os
import random

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SEEDS_DIR = os.path.join(BASE_DIR, "seeds")
os.makedirs(SEEDS_DIR, exist_ok=True)

rng = random.Random(42)

BUSINESS_LINES = {
    "B2C_Prepaid": 8.5,
    "B2C_Postpaid": 24.0,
    "OTT_Streaming": 6.0,
    "FWA_Broadband": 32.0,
}
CHANNELS = ["Organic", "Paid_Social", "Referral", "Retail"]
DEVICES = ["android", "ios", "web"]
REGIONS = ["Dhaka", "Chattogram", "Sylhet", "Khulna"]
EVENT_TYPES = ["play", "play", "play", "pause", "subscribe", "error"]
SCENARIO_MULT = {
    "Budget": 1.00,
    "Adjustment": 0.98,
    "FC_3_9": 1.02,
    "FC_6_6": 1.04,
    "FC_9_3": 1.03,
}


def main() -> None:
    start_date = date(2025, 1, 1)
    subscribers = []
    sub_csv = os.path.join(SEEDS_DIR, "raw_subscribers.csv")
    for idx in range(1, 301):
        sid = f"SUB-{idx:04d}"
        bl = rng.choice(list(BUSINESS_LINES.keys()))
        signup_offset = rng.randint(0, 330)
        s_date = start_date + timedelta(days=signup_offset)
        plan = round(BUSINESS_LINES[bl] * rng.uniform(0.85, 1.25), 2)
        is_churned = 1 if rng.random() < 0.22 else 0
        c_date = ""
        if is_churned:
            churn_day = min(date(2025, 12, 28), s_date + timedelta(days=rng.randint(35, 180)))
            c_date = churn_day.isoformat()
        subscribers.append(
            {
                "subscriber_id": sid,
                "business_line": bl,
                "signup_date": s_date.isoformat(),
                "acquisition_channel": rng.choice(CHANNELS),
                "monthly_plan_usd": plan,
                "is_churned": is_churned,
                "churn_date": c_date,
            }
        )

    with open(sub_csv, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(subscribers[0].keys()))
        w.writeheader()
        w.writerows(subscribers)

    # 1,200 OTT JSON telemetry events (including ~20 intentional duplicate event_ids for dedup testing)
    events_csv = os.path.join(SEEDS_DIR, "raw_ott_events.csv")
    events_rows = []
    for eid in range(1, 1181):
        sub = rng.choice(subscribers)
        s_dt = datetime.strptime(sub["signup_date"], "%Y-%m-%d")
        ev_dt = min(datetime(2025, 12, 31, 23, 59), s_dt + timedelta(days=rng.randint(0, 150), hours=rng.randint(0, 23)))
        ev_type = rng.choice(EVENT_TYPES)
        watch_sec = rng.randint(120, 3600) if ev_type in ("play", "pause") else rng.randint(0, 45)
        payload = json.dumps(
            {
                "event_type": ev_type,
                "watch_sec": watch_sec,
                "device": rng.choice(DEVICES),
                "region": rng.choice(REGIONS),
            },
            separators=(",", ":"),
        )
        events_rows.append(
            {
                "event_id": f"EVT-{eid:05d}",
                "subscriber_id": sub["subscriber_id"],
                "event_ts": ev_dt.strftime("%Y-%m-%d %H:%M:%S"),
                "payload_json": payload,
            }
        )
    # Add 20 late-arriving duplicate event rows to verify QUALIFY / row_number dedup
    for dup in events_rows[:20]:
        events_rows.append(dict(dup))

    with open(events_csv, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=["event_id", "subscriber_id", "event_ts", "payload_json"])
        w.writeheader()
        w.writerows(events_rows)

    # Monthly billing actuals (~1,500 rows) + track monthly actuals by business_line for planning seed
    billing_csv = os.path.join(SEEDS_DIR, "raw_billing_actuals.csv")
    billing_rows = []
    actual_totals = {}
    bill_id = 1
    for sub in subscribers:
        s_dt = date.fromisoformat(sub["signup_date"])
        end_dt = date.fromisoformat(sub["churn_date"]) if sub["churn_date"] else date(2025, 12, 31)
        cur = date(s_dt.year, s_dt.month, 1)
        end_m = date(end_dt.year, end_dt.month, 1)
        while cur <= end_m:
            rev = round(float(sub["monthly_plan_usd"]) * rng.uniform(0.9, 1.15), 2)
            gb = round(rng.uniform(4.0, 85.0), 2)
            status = "refunded" if rng.random() < 0.04 else "settled"
            billing_rows.append(
                {
                    "billing_id": f"BIL-{bill_id:06d}",
                    "subscriber_id": sub["subscriber_id"],
                    "billing_month": cur.isoformat(),
                    "revenue_usd": rev,
                    "data_gb_used": gb,
                    "status": status,
                }
            )
            if status == "settled":
                key = (cur.isoformat(), sub["business_line"])
                actual_totals[key] = actual_totals.get(key, 0.0) + rev
            bill_id += 1
            cur = date(cur.year + (1 if cur.month == 12 else 0), 1 if cur.month == 12 else cur.month + 1, 1)

    with open(billing_csv, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(
            f, fieldnames=["billing_id", "subscriber_id", "billing_month", "revenue_usd", "data_gb_used", "status"]
        )
        w.writeheader()
        w.writerows(billing_rows)

    # Multi-scenario financial plan rows (12 months x 4 business lines x 5 scenarios = 240 rows)
    plan_csv = os.path.join(SEEDS_DIR, "raw_revenue_plan.csv")
    plan_rows = []
    pid = 1
    for month_num in range(1, 13):
        m_str = date(2025, month_num, 1).isoformat()
        for bl in BUSINESS_LINES:
            base_actual = actual_totals.get((m_str, bl), 250.0)
            for scen, mult in SCENARIO_MULT.items():
                planned = round(max(100.0, base_actual * mult * rng.uniform(0.95, 1.05)), 2)
                plan_rows.append(
                    {
                        "plan_id": f"PLN-{pid:04d}",
                        "plan_month": m_str,
                        "business_line": bl,
                        "scenario": scen,
                        "planned_revenue_usd": planned,
                    }
                )
                pid += 1

    with open(plan_csv, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(
            f, fieldnames=["plan_id", "plan_month", "business_line", "scenario", "planned_revenue_usd"]
        )
        w.writeheader()
        w.writerows(plan_rows)

    print(
        f"Seeds generated: subscribers={len(subscribers)}, events={len(events_rows)}, "
        f"billing={len(billing_rows)}, revenue_plan={len(plan_rows)}"
    )


if __name__ == "__main__":
    main()
