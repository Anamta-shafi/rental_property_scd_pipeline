                    ┌─────────────────────────┐
                    │   Python / Faker        │
                    │   Data Generator        │
                    └────────────┬────────────┘
                                 │
                                 │
                    ┌────────────▼────────────┐
                    │      Apache Airflow     │
                    │      Orchestration      │
                    │                         │
                    │  1. Generate CSV file   │
                    │  2. Upload to S3        │
                    └────────────┬────────────┘
                                 │
                                 │
                                 ▼
                    ┌─────────────────────────┐
                    │       AWS S3 Bucket     │
                    │   CSV File Landing Zone │
                    └────────────┬────────────┘
                                 │
                         S3 Event Notification
                                 │
                                 ▼
                    ┌─────────────────────────┐
                    │       Amazon SQS        │
                    │      Queue / Events     │
                    └────────────┬────────────┘
                                 │
                                 ▼
                    ┌─────────────────────────┐
                    │       Snowpipe          │
                    │   Automatic Ingestion   │
                    └────────────┬────────────┘
                                 │
                                 ▼
                    ┌─────────────────────────┐
                    │       Snowflake         │
                    │        RAW Layer        │
                    └────────────┬────────────┘
                                 │
                                 ▼
                    ┌─────────────────────────┐
                    │      SCD Type 2         │
                    │   Historical Processing │
                    └─────────────────────────┘