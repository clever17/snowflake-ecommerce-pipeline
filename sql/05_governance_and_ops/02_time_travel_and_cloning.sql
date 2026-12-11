-- =============================================================================
-- 02_time_travel_and_cloning.sql
-- Purpose: Demonstrate Snowflake Time Travel, UNDROP, and Zero-Copy Cloning
-- =============================================================================

USE ROLE ECOM_DATA_ENGINEER;
USE WAREHOUSE ECOM_TRANSFORM_WH;
USE DATABASE ECOMMERCE_DB;

-- ============================================================================
-- 1. ZERO-COPY CLONING (Instant Dev/QA environment with zero extra storage cost)
-- ============================================================================
CREATE OR REPLACE DATABASE ECOMMERCE_DB_DEV CLONE ECOMMERCE_DB;

-- Verify cloned objects exist immediately
SHOW TABLES IN SCHEMA ECOMMERCE_DB_DEV.CURATED;

-- Clean up dev clone when done testing:
-- DROP DATABASE IF EXISTS ECOMMERCE_DB_DEV;

-- ============================================================================
-- 2. TIME TRAVEL (Query historical state & recover from accidental DML/DDL)
-- ============================================================================

-- Example A: Query FACT_ORDERS as it existed 5 minutes ago
SELECT COUNT(*) AS ROW_COUNT_5_MIN_AGO
FROM ECOMMERCE_DB.CURATED.FACT_ORDERS AT (OFFSET => -60 * 5);

-- Example B: Simulate an accidental DELETE and recover via Time Travel
-- DELETE FROM ECOMMERCE_DB_DEV.CURATED.FACT_ORDERS WHERE REGION = 'APAC';
-- CREATE OR REPLACE TABLE ECOMMERCE_DB_DEV.CURATED.FACT_ORDERS_RECOVERED
--   CLONE ECOMMERCE_DB_DEV.CURATED.FACT_ORDERS BEFORE (STATEMENT => LAST_QUERY_ID());

-- Example C: Recover an accidentally dropped table using UNDROP
-- DROP TABLE ECOMMERCE_DB_DEV.CURATED.FACT_ORDERS;
-- UNDROP TABLE ECOMMERCE_DB_DEV.CURATED.FACT_ORDERS;
