-- =============================================================================
-- 02_performance_optimization.sql
-- Purpose: Clustering Keys, Search Optimization, Materialized Views & Profiling
-- =============================================================================

USE ROLE ECOM_DATA_ENGINEER;
USE WAREHOUSE ECOM_TRANSFORM_WH;
USE DATABASE ECOMMERCE_DB;
USE SCHEMA CURATED;

-- 1. Clustering Key on FACT_ORDERS (optimizes micro-partition pruning for date/region filters)
ALTER TABLE ECOMMERCE_DB.CURATED.FACT_ORDERS
  CLUSTER BY (ORDER_DATE, REGION);

-- Inspect clustering depth & overlap (ideal average_depth close to 1.0)
SELECT SYSTEM$CLUSTERING_INFORMATION('ECOMMERCE_DB.CURATED.FACT_ORDERS', '(ORDER_DATE, REGION)');

-- 2. Search Optimization Service (accelerates point-lookup queries like WHERE ORDER_ID = '...')
-- Note: Available on Enterprise Edition and higher.
-- ALTER TABLE ECOMMERCE_DB.CURATED.FACT_ORDERS ADD SEARCH OPTIMIZATION ON EQUALITY(ORDER_ID, CUSTOMER_ID);

-- 3. Materialized View for ultra-fast BI dashboard queries on Payment Methods
CREATE OR REPLACE MATERIALIZED VIEW MV_PAYMENT_METHOD_METRICS AS
SELECT
  ORDER_DATE,
  REGION,
  PAYMENT_METHOD,
  COUNT(ORDER_ID)  AS ORDER_COUNT,
  SUM(NET_AMOUNT)  AS TOTAL_REVENUE
FROM ECOMMERCE_DB.CURATED.FACT_ORDERS
GROUP BY ORDER_DATE, REGION, PAYMENT_METHOD;

-- 4. Query Profiling & Credit Attribution Queries (run as ACCOUNTADMIN or MONITOR role)
-- Top 10 longest-running queries in the last 24 hours:
/*
SELECT
  QUERY_ID,
  USER_NAME,
  WAREHOUSE_NAME,
  TOTAL_ELAPSED_TIME / 1000 AS ELAPSED_SECONDS,
  BYTES_SCANNED / POWER(1024, 3) AS GB_SCANNED,
  PARTITIONS_SCANNED,
  PARTITIONS_TOTAL,
  LEFT(QUERY_TEXT, 120) AS QUERY_SNIPPET
FROM SNOWFLAKE.ACCOUNT_USAGE.QUERY_HISTORY
WHERE START_TIME >= DATEADD(HOURS, -24, CURRENT_TIMESTAMP())
  AND DATABASE_NAME = 'ECOMMERCE_DB'
ORDER BY TOTAL_ELAPSED_TIME DESC
LIMIT 10;
*/
