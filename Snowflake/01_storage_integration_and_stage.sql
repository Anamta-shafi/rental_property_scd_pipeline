-- =========================================================
-- 01_storage_integration_and_stage.sql
-- Sets up the S3 storage integration, database/schema,
-- and the external stage pointing at the S3 bucket.
-- =========================================================

-- Storage integration linking Snowflake to your AWS S3 bucket via IAM role
CREATE STORAGE INTEGRATION snowflake_s3_integration
  TYPE = EXTERNAL_STAGE
  STORAGE_PROVIDER = 'S3'
  STORAGE_AWS_ROLE_ARN = '<your_aws_role_arn>'
  ENABLED = TRUE
  STORAGE_ALLOWED_LOCATIONS = (
    '<s3_bucket_url>'
  );

-- Database and schema for raw property data
CREATE DATABASE IF NOT EXISTS RENTAL_PROPERTY_DB;

CREATE SCHEMA IF NOT EXISTS RENTAL_PROPERTY_DB.RAW;

-- External stage referencing the S3 bucket via the storage integration
CREATE STAGE RENTAL_PROPERTY_DB.RAW.PROPERTY_S3_STAGE
  URL = '<s3_bucket_url>/'
  STORAGE_INTEGRATION = snowflake_s3_integration;

-- Sanity check: list files visible in the stage
LIST @RENTAL_PROPERTY_DB.RAW.PROPERTY_S3_STAGE;
