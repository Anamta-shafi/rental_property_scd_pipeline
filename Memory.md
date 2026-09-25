
---

# 5. Updated `MEMORY.md`

This is the one I would use for your model-to-model handoff:

```markdown
# MEMORY.md

# RENTAL PROPERTY SCD TYPE 2 PIPELINE

This file contains the current project context for AI-assisted
development.

READ THIS FILE BEFORE MODIFYING THE PROJECT.

Do not restart or redesign the project unless explicitly requested.

---

# 1. PROJECT

Repository:

rental_property_scd_pipeline

GitHub:

https://github.com/Anamta-shafi/rental_property_scd_pipeline

Goal:

Build an end-to-end SCD Type 2 data engineering pipeline for
synthetic real-estate listing data.

---

# 2. IMPORTANT DATA SOURCE DECISION

IMPORTANT:

This project is NOT currently using the Pakistani Kaggle dataset.

The source data is generated synthetically by:

simulator/generate_data.py

The generator uses Faker and Python's random/UUID libraries.

Do NOT replace the generator with the Kaggle dataset unless
explicitly requested.

---

# 3. SYNTHETIC DATA GENERATOR

File:

simulator/generate_data.py

The provided generator:

1. Creates N properties.
2. Keeps their static attributes unchanged.
3. Simulates daily changes.
4. Produces one FULL CSV snapshot per day.

Default:

250 properties

Default:

7 days

Example:

properties_20260925.csv
properties_20260926.csv
properties_20260927.csv

---

# 4. GENERATED COLUMNS

The generator creates:

property_id
address
city
state
zip_code
property_type
bedrooms
bathrooms
square_feet
lot_size_sqft
year_built
listed_date
list_price
status
listing_agent
snapshot_date

---

# 5. STATIC ATTRIBUTES

The following attributes are intended to remain unchanged:

property_id
address
city
state
zip_code
property_type
bedrooms
bathrooms
square_feet
lot_size_sqft
year_built
listed_date

---

# 6. SLOWLY CHANGING ATTRIBUTES

The generator can change:

list_price
status
listing_agent

These are the primary SCD Type 2 attributes.

---

# 7. SNAPSHOT DESIGN

IMPORTANT:

The generator produces FULL snapshots.

A generated file contains ALL properties, not only changed
properties.

Example:

properties_20260925.csv
    -> 250 rows

properties_20260926.csv
    -> 250 rows

properties_20260927.csv
    -> 250 rows

The same property IDs continue across the simulated days.

---

# 8. HOW THE CURRENT GENERATOR WORKS

The generator creates:

properties = [make_property(fake) for _ in range(args.num_properties)]

Then:

Day 0:
write initial snapshot.

Day 1 onward:
call maybe_mutate() on every property.

Then:
write another full snapshot.

This means the same execution can generate a sequence of related
snapshots.

---

# 9. IMPORTANT AIRFLOW CONSIDERATION

The current generator keeps the property state in memory.

Therefore:

Running:

python generate_data.py --days 7

creates a coherent 7-day simulation.

However, running:

python generate_data.py --days 1

again on the next day creates a NEW set of properties.

Do not claim that the current implementation provides persistent
cross-run state.

If continuous daily Airflow execution is required, the generator
will need persistent state or another design.

---

# 10. AIRFLOW

Airflow is the orchestration layer.

DAG:

airflow/dags/rental_property_simulator.py

Airflow should call the generator.

Airflow should NOT duplicate the generator's mutation logic.

Desired responsibility:

Airflow
    -> trigger generator

Python/Faker
    -> generate snapshots

---

# 11. DOCKER

Airflow runs inside Docker.

Do NOT install Airflow directly in WSL.

Docker Desktop + WSL2 are used to run the containers.

Main files:

Dockerfile
docker-compose.yml
requirements.txt

---

# 12. AIRFLOW SERVICES

docker-compose.yml contains:

postgres
airflow-init
airflow-api-server
airflow-scheduler
airflow-dag-processor
airflow-triggerer

PostgreSQL is Airflow's metadata database.

It is NOT the rental data warehouse.

---

# 13. AIRFLOW UI

URL:

http://localhost:8080

Development credentials:

username:
admin

password:
admin

---

# 14. PROJECT STRUCTURE

Expected:

rental_property_scd_pipeline/
│
├── README.md
├── ARCHITECTURE.md
├── MEMORY.md
├── Dockerfile
├── docker-compose.yml
├── requirements.txt
│
├── airflow/
│   └── dags/
│       └── rental_property_simulator.py
│
├── simulator/
│   └── generate_data.py
│
├── terraform/
│
└── snowflake/

There is NO need for:

data/base/
data/state/

The current generator does not use a base/current state folder
architecture.

If generated CSVs are stored locally before uploading to S3, they
can be placed under:

data/generated/

---

# 15. MAIN CLOUD ARCHITECTURE

Python/Faker
    |
    v
Daily full CSV
    |
    v
AWS S3
    |
    v
S3 Event Notification
    |
    v
SQS
    |
    v
Snowpipe
    |
    v
Snowflake RAW
    |
    v
SCD Type 2
    |
    v
PROPERTY_HISTORY_DIM

---

# 16. RESPONSIBILITIES

Python:

Synthetic source-data generation.

Airflow:

Orchestration.

S3:

File landing/storage.

S3 Event Notification:

Detect newly uploaded files.

SQS:

Messaging/event delivery.

Snowpipe:

Automated ingestion into Snowflake.

Snowflake:

RAW storage and SCD processing.

Terraform:

AWS infrastructure provisioning.

---

# 17. SCD TYPE 2

The purpose is to preserve property history.

Example:

property_id | list_price | status | effective_from | effective_to | is_current

101 | 500000 | Active | 2026-09-25 | 2026-09-26 | FALSE

101 | 525000 | Active | 2026-09-26 | NULL | TRUE

The old record remains available.

The new version becomes the current record.

---

# 18. WHY FULL SNAPSHOTS

The source generator intentionally produces FULL daily snapshots.

This simulates a source system that exports its complete current
property inventory periodically.

The SCD pipeline determines which properties changed between
snapshots.

This is an important part of the project design.

---

# 19. TERRAFORM

Terraform provisions AWS infrastructure.

Expected components:

S3
SQS
S3 Event Notification
IAM
related AWS resources

Terraform is infrastructure-as-code.

---

# 20. DEVELOPMENT ORDER

Current priority:

1. Start Docker Desktop.
2. Run docker compose build.
3. Run docker compose up.
4. Open Airflow UI.
5. Verify DAG appears.
6. Trigger the DAG.
7. Verify synthetic CSV files are generated.
8. Verify the generated snapshots contain the expected columns.
9. Verify multiple snapshots represent the same properties with
   changes.
10. Connect S3.
11. Configure S3 Event Notification.
12. Configure SQS.
13. Configure Snowpipe.
14. Load snapshots into Snowflake RAW.
15. Implement SCD Type 2.
16. Test historical records.

---

# 21. DO NOT DO

Do NOT:

- switch to Kaggle unless requested
- add base/current/generated state architecture unnecessarily
- replace the synthetic generator
- duplicate generator logic in Airflow
- make Snowflake ingestion dependent on Airflow
- overwrite SCD historical records
- add ML/prediction
- add Spark/Kafka/Kubernetes without a project requirement
- redesign the architecture without discussing it

---

# 22. CURRENT STATUS

Completed:

[✓] GitHub repository
[✓] Synthetic Faker generator
[✓] SCD Type 2 architecture
[✓] Docker-based Airflow approach
[✓] Docker Compose configuration
[✓] Airflow UI configuration
[✓] Architecture design
[✓] Project memory file

Current stage:

Dockerized Airflow setup and testing of the synthetic generator.

Next immediate goal:

Run the Airflow DAG and verify that the supplied
simulator/generate_data.py successfully creates the daily snapshot
CSV files.

---

# 23. HANDOFF INSTRUCTION FOR NEXT AI

When continuing this project:

1. Read MEMORY.md.
2. Inspect the actual repository.
3. Inspect the current generator.
4. Inspect the current DAG.
5. Inspect docker-compose.yml.
6. Determine what has actually been completed.
7. Continue from the current stage.

Do not assume planned components are already implemented.

Preserve the existing architecture unless there is a clear reason
to change it.

When changing a file, prefer providing the complete replacement file
when practical.

Explain architectural changes before making them.