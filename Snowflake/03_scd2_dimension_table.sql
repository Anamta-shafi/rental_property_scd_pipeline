-- =========================================================
-- 03_scd2_dimension_table.sql
-- Slowly Changing Dimension (Type 2) target table that
-- tracks history of property attribute changes over time.
-- =========================================================

CREATE OR REPLACE TABLE PROPERTY_HISTORY_DIM (
    property_id           VARCHAR,
    address                VARCHAR,
    city                   VARCHAR,
    state                  VARCHAR,
    zip_code               VARCHAR,
    property_type          VARCHAR,
    bedrooms               NUMBER,
    bathrooms              NUMBER,
    square_feet            NUMBER,
    lot_size_sqft          NUMBER,
    year_built             NUMBER,
    listed_date            DATE,

    list_price             NUMBER(12,2),
    status                 VARCHAR,
    listing_agent          VARCHAR,

    snapshot_date          DATE,

    effective_start_date   DATE,
    effective_end_date     DATE,
    is_current             BOOLEAN
);
