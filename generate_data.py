#!/usr/bin/env python3
"""
Synthetic real estate listing data generator for the Terraform SCD demo.

Generates N properties once (their static attributes never change), then
simulates a daily extract for --days days. On each day a random subset of
properties experience a change to one of the "slowly changing" attributes
(list_price, status, listing_agent). Each day's file is a FULL snapshot of
every property's current state on that day -- this mirrors how a real
source system (an MLS export, a CRM extract, etc.) would land data, and is
exactly the kind of feed an SCD pipeline is built to consume.

Output: one CSV per day at <out>/properties_YYYYMMDD.csv, all with the same
column order so Snowflake's external stage can use positional COPY.
"""

import argparse
import csv
import random
import uuid
from datetime import date, timedelta

from faker import Faker

COLUMNS = [
    "property_id",
    "address",
    "city",
    "state",
    "zip_code",
    "property_type",
    "bedrooms",
    "bathrooms",
    "square_feet",
    "lot_size_sqft",
    "year_built",
    "listed_date",
    "list_price",
    "status",
    "listing_agent",
    "snapshot_date",
]

PROPERTY_TYPES = ["Single Family", "Condo", "Townhouse", "Multi-Family", "Land"]
STATUSES = ["Active", "Pending", "Sold", "Off Market"]

# Simple, realistic-ish status transition model. Terminal states rarely move.
STATUS_TRANSITIONS = {
    "Active": ["Pending", "Off Market"],
    "Pending": ["Sold", "Active"],
    "Sold": ["Sold"],
    "Off Market": ["Active", "Off Market"],
}


def make_property(fake: Faker) -> dict:
    property_type = random.choice(PROPERTY_TYPES)
    bedrooms = 0 if property_type == "Land" else random.randint(1, 6)
    bathrooms = 0 if property_type == "Land" else round(random.uniform(1, 4.5), 1)
    square_feet = 0 if property_type == "Land" else random.randint(600, 5500)
    lot_size = random.randint(1000, 43560)
    year_built = 0 if property_type == "Land" else random.randint(1920, 2025)
    list_price = random.randint(120_000, 2_500_000)
    listed_date = fake.date_between(start_date="-2y", end_date="-30d")

    return {
        "property_id": str(uuid.uuid4()),
        "address": fake.street_address().replace(",", ""),
        "city": fake.city(),
        "state": fake.state_abbr(),
        "zip_code": fake.zipcode(),
        "property_type": property_type,
        "bedrooms": bedrooms,
        "bathrooms": bathrooms,
        "square_feet": square_feet,
        "lot_size_sqft": lot_size,
        "year_built": year_built,
        "listed_date": listed_date.isoformat(),
        "list_price": list_price,
        "status": "Active",
        "listing_agent": fake.name(),
        "_status_history_len": 0,  # internal bookkeeping, not written out
    }


def maybe_mutate(prop: dict, fake: Faker, day_index: int) -> bool:
    """Randomly mutate a property's slowly-changing attributes in place.
    Returns True if anything changed."""
    changed = False

    # Price change: ~12% chance per day, skip for already-Sold/terminal listings
    if prop["status"] != "Sold" and random.random() < 0.12:
        pct = random.uniform(-0.08, 0.05)  # price cuts more common than raises
        prop["list_price"] = max(50_000, round(prop["list_price"] * (1 + pct), -2))
        changed = True

    # Status transition: ~10% chance per day
    if random.random() < 0.10:
        options = STATUS_TRANSITIONS[prop["status"]]
        new_status = random.choice(options)
        if new_status != prop["status"]:
            prop["status"] = new_status
            changed = True

    # Agent reassignment: rare, ~2% chance per day
    if random.random() < 0.02:
        prop["listing_agent"] = fake.name()
        changed = True

    return changed


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", required=True, help="Output directory for CSV snapshots")
    parser.add_argument("--num-properties", type=int, default=250)
    parser.add_argument("--days", type=int, default=7)
    parser.add_argument("--start-date", default=None, help="YYYY-MM-DD, defaults to (today - days + 1)")
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()

    random.seed(args.seed)
    fake = Faker()
    Faker.seed(args.seed)

    import os

    os.makedirs(args.out, exist_ok=True)

    if args.start_date:
        start = date.fromisoformat(args.start_date)
    else:
        start = date.today() - timedelta(days=args.days - 1)

    properties = [make_property(fake) for _ in range(args.num_properties)]

    total_changes = 0
    for day_index in range(args.days):
        snapshot_date = start + timedelta(days=day_index)
        file_path = os.path.join(args.out, f"properties_{snapshot_date.strftime('%Y%m%d')}.csv")

        # Day 0 is the "as-is" baseline snapshot; mutate from day 1 onward
        if day_index > 0:
            for prop in properties:
                if maybe_mutate(prop, fake, day_index):
                    total_changes += 1

        with open(file_path, "w", newline="") as f:
            writer = csv.writer(f)
            writer.writerow(COLUMNS)
            for prop in properties:
                row = {**prop, "snapshot_date": snapshot_date.isoformat()}
                writer.writerow([row[c] for c in COLUMNS])

        print(f"Wrote {file_path} ({args.num_properties} properties)")

    print(f"\nDone. {args.days} daily snapshots, {args.num_properties} properties, "
          f"{total_changes} tracked-attribute changes simulated across the run.")


if __name__ == "__main__":
    main()
