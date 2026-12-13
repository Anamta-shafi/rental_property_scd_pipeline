-- =========================================================
-- 04_scd2_load_transaction.sql
-- SCD Type 2 merge logic: expires changed current records
-- and inserts new/changed versions from the latest raw
-- snapshot per property. Run this after each raw load.
-- =========================================================

BEGIN;

-- =========================================================
-- STEP 1: Get the latest RAW record for each property
-- =========================================================

CREATE OR REPLACE TEMPORARY TABLE LATEST_PROPERTY_RAW AS
SELECT *
FROM PROPERTY_RAW
QUALIFY ROW_NUMBER() OVER (
    PARTITION BY property_id
    ORDER BY snapshot_date DESC
) = 1;


-- =========================================================
-- STEP 2: Expire CURRENT records whose SCD attributes changed
-- =========================================================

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


-- =========================================================
-- STEP 3: Insert NEW properties and NEW versions
-- =========================================================

INSERT INTO PROPERTY_HISTORY_DIM (
    property_id,
    address,
    city,
    state,
    zip_code,
    property_type,
    bedrooms,
    bathrooms,
    square_feet,
    lot_size_sqft,
    year_built,
    listed_date,
    list_price,
    status,
    listing_agent,
    snapshot_date,
    effective_start_date,
    effective_end_date,
    is_current
)
SELECT
    r.property_id,
    r.address,
    r.city,
    r.state,
    r.zip_code,
    r.property_type,
    r.bedrooms,
    r.bathrooms,
    r.square_feet,
    r.lot_size_sqft,
    r.year_built,
    r.listed_date,
    r.list_price,
    r.status,
    r.listing_agent,
    r.snapshot_date,
    r.snapshot_date,
    NULL,
    TRUE
FROM LATEST_PROPERTY_RAW r
LEFT JOIN PROPERTY_HISTORY_DIM h
    ON h.property_id = r.property_id
   AND h.is_current = TRUE
WHERE h.property_id IS NULL;


-- =========================================================
-- STEP 4: Commit the complete SCD operation
-- =========================================================

COMMIT;

-- Validation query
SELECT *
FROM PROPERTY_HISTORY_DIM;
