-- =========================================================
-- 05_scd2_automation_task.sql
-- Automates the SCD2 load so you don't have to run
-- 04_scd2_load_transaction.sql manually.
--
-- Pattern: STREAM (tracks new rows in PROPERTY_RAW) + TASK
-- (runs on a schedule, but only does work when the stream
-- actually has new data -> no wasted compute).
-- =========================================================

USE DATABASE RENTAL_PROPERTY_DB;
USE SCHEMA RAW;

-- =========================================================
-- STEP 1: Stream to track new rows arriving via the pipe
-- =========================================================

CREATE OR REPLACE STREAM PROPERTY_RAW_STREAM ON TABLE PROPERTY_RAW;

-- =========================================================
-- STEP 2: Wrap the SCD2 logic in a stored procedure
--         (tasks can only execute a single statement,
--          so the multi-step merge needs to live in a proc)
-- =========================================================

CREATE OR REPLACE PROCEDURE SP_LOAD_PROPERTY_HISTORY_DIM()
RETURNS STRING
LANGUAGE SQL
AS
$$
BEGIN
    -- Latest CHANGED record per property, read from the STREAM
    -- (must be a plain INSERT...SELECT, not CREATE TABLE AS SELECT,
    --  otherwise Snowflake will NOT advance the stream offset)
    CREATE OR REPLACE TEMPORARY TABLE LATEST_PROPERTY_RAW (
        property_id     VARCHAR,
        address         VARCHAR,
        city            VARCHAR,
        state           VARCHAR,
        zip_code        VARCHAR,
        property_type   VARCHAR,
        bedrooms        NUMBER,
        bathrooms       NUMBER,
        square_feet     NUMBER,
        lot_size_sqft   NUMBER,
        year_built      NUMBER,
        listed_date     DATE,
        list_price      NUMBER(12,2),
        status          VARCHAR,
        listing_agent   VARCHAR,
        snapshot_date   DATE
    );

    INSERT INTO LATEST_PROPERTY_RAW
    SELECT
        property_id, address, city, state, zip_code, property_type,
        bedrooms, bathrooms, square_feet, lot_size_sqft, year_built,
        listed_date, list_price, status, listing_agent, snapshot_date
    FROM PROPERTY_RAW_STREAM
    WHERE METADATA$ACTION = 'INSERT'
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY property_id
        ORDER BY snapshot_date DESC
    ) = 1;

    -- Expire current records whose tracked attributes changed
    UPDATE PROPERTY_HISTORY_DIM h
    SET
        effective_end_date = r.snapshot_date,
        is_current = FALSE
    FROM LATEST_PROPERTY_RAW r
    WHERE h.property_id = r.property_id
      AND h.is_current = TRUE
      AND (
           NOT EQUAL_NULL(h.list_price, r.list_price)
        OR NOT EQUAL_NULL(h.status, r.status)
        OR NOT EQUAL_NULL(h.listing_agent, r.listing_agent)
      );

    -- Insert new properties and new versions of changed ones
    INSERT INTO PROPERTY_HISTORY_DIM (
        property_id, address, city, state, zip_code, property_type,
        bedrooms, bathrooms, square_feet, lot_size_sqft, year_built,
        listed_date, list_price, status, listing_agent, snapshot_date,
        effective_start_date, effective_end_date, is_current
    )
    SELECT
        r.property_id, r.address, r.city, r.state, r.zip_code, r.property_type,
        r.bedrooms, r.bathrooms, r.square_feet, r.lot_size_sqft, r.year_built,
        r.listed_date, r.list_price, r.status, r.listing_agent, r.snapshot_date,
        r.snapshot_date, NULL, TRUE
    FROM LATEST_PROPERTY_RAW r
    LEFT JOIN PROPERTY_HISTORY_DIM h
        ON h.property_id = r.property_id
       AND h.is_current = TRUE
    WHERE h.property_id IS NULL;

    RETURN 'SCD2 load complete';
END;
$$;

-- =========================================================
-- STEP 3: Task that runs on a schedule, only firing the
--         procedure when the stream has unconsumed data
-- =========================================================

CREATE OR REPLACE TASK PROPERTY_SCD2_TASK
  WAREHOUSE = '<your_warehouse_name>'   -- e.g. COMPUTE_WH
  SCHEDULE = '1 MINUTE'                  -- matches ~2-minute S3 load cadence (1 min is Snowflake's floor)
WHEN
  SYSTEM$STREAM_HAS_DATA('PROPERTY_RAW_STREAM')
AS
  CALL SP_LOAD_PROPERTY_HISTORY_DIM();

-- Tasks are created SUSPENDED by default - must explicitly resume
ALTER TASK PROPERTY_SCD2_TASK RESUME;

-- =========================================================
-- Useful checks
-- =========================================================

-- Confirm the task is running
SHOW TASKS LIKE 'PROPERTY_SCD2_TASK';

-- Check recent task run history / errors
SELECT *
FROM TABLE(INFORMATION_SCHEMA.TASK_HISTORY(
    TASK_NAME => 'PROPERTY_SCD2_TASK'
))
ORDER BY SCHEDULED_TIME DESC;

-- To pause automation later:
-- ALTER TASK PROPERTY_SCD2_TASK SUSPEND;
