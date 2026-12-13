-- =========================================================
-- 02_raw_table_and_pipe.sql
-- Raw landing table for property data + Snowpipe to
-- auto-ingest new files from the S3 stage.
-- =========================================================

-- Raw landing table (one row per snapshot per property)
CREATE TABLE RENTAL_PROPERTY_DB.RAW.PROPERTY_RAW (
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

-- Snowpipe: auto-ingest CSV files landing in the stage into PROPERTY_RAW
CREATE OR REPLACE PIPE RENTAL_PROPERTY_DB.RAW.PROPERTY_PIPE
  AUTO_INGEST = TRUE
AS
COPY INTO RENTAL_PROPERTY_DB.RAW.PROPERTY_RAW
FROM @PROPERTY_S3_STAGE
FILE_FORMAT = (TYPE = CSV SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"')
ON_ERROR = 'CONTINUE';

-- Validation query
SELECT * FROM RENTAL_PROPERTY_DB.RAW.PROPERTY_RAW;
