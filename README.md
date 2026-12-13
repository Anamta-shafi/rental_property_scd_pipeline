# Rental Property Data Engineering Pipeline – SCD Type 2

An end-to-end cloud data engineering project that automates rental property data generation, ingestion, and historical data tracking using AWS, Apache Airflow, and Snowflake.

## Project Overview

This project implements an automated data pipeline that generates rental property data, uploads it to Amazon S3, ingests it into Snowflake using Snowpipe, and maintains historical changes through Slowly Changing Dimension Type 2 (SCD2).

The pipeline demonstrates cloud-based data ingestion, event-driven processing, workflow orchestration, and historical data management.

## Architecture

```text
Python / Faker
      |
      v
Apache Airflow
(Orchestration)
      |
      v
Amazon S3
(CSV Landing Zone)
      |
      | S3 Event Notification
      v
Amazon SQS
(Event Queue)
      |
      v
Snowpipe
(Automatic Ingestion)
      |
      v
Snowflake
(RAW Layer)
      |
      v
SCD Type 2
(Historical Tracking)
```

## Technology Stack

| Technology | Purpose |
|---|---|
| Python | Data generation and processing |
| Faker | Synthetic rental property data generation |
| Apache Airflow | Workflow orchestration |
| Docker | Containerized Airflow environment |
| Amazon S3 | Cloud data storage |
| Amazon SQS | Event notification and messaging |
| AWS IAM | Cloud access and permissions |
| Terraform | Infrastructure as Code |
| Snowflake | Cloud data warehouse |
| Snowpipe | Automated data ingestion |
| SQL | Data transformation and SCD2 implementation |
| dbt | Data transformation tooling |

## Pipeline Workflow

### 1. Data Generation
- Python and Faker generate synthetic rental property records.
- Data is structured and exported into CSV files.

### 2. Workflow Orchestration
- Apache Airflow manages and schedules pipeline execution.
- The workflow generates CSV files and uploads them to Amazon S3.

### 3. Cloud Storage
- Amazon S3 acts as the landing zone for incoming rental property data.
- CSV files are stored for downstream ingestion.

### 4. Event-Driven Processing
- S3 event notifications trigger messages to Amazon SQS.
- SQS acts as the event notification mechanism for Snowpipe.

### 5. Automated Data Ingestion
- Snowpipe automatically loads incoming CSV data into Snowflake.
- Records are initially ingested into the RAW layer.

### 6. Historical Data Management – SCD Type 2
- Historical changes in rental property records are tracked.
- New versions of changed records are maintained rather than simply overwriting existing records.
- This preserves historical information for analysis.

## Infrastructure as Code

Terraform is used to define and manage AWS infrastructure, helping make the cloud environment reproducible and easier to maintain.

## Key Learning Outcomes

- Building automated data engineering pipelines.
- Implementing event-driven cloud data ingestion.
- Orchestrating workflows using Apache Airflow.
- Working with AWS storage and messaging services.
- Automating Snowflake data ingestion with Snowpipe.
- Implementing Slowly Changing Dimension Type 2.
- Managing cloud infrastructure using Terraform.
- Working with containerized data engineering environments.

## Project Goal

To build a scalable and automated rental property data pipeline that combines cloud infrastructure, workflow orchestration, event-driven ingestion, and historical data management into a unified data engineering solution.

---

**Project Category:** Cloud Data Engineering  
**Architecture:** Event-Driven Data Pipeline  
**Historical Processing:** Slowly Changing Dimension Type 2 (SCD2)
