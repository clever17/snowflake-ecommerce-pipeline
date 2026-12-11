-- =============================================================================
-- 02_dynamic_tables.sql
-- Purpose: Declarative Incremental Pipelines using Snowflake Dynamic Tables
--   Showcases modern Snowflake alternative to manual Streams + Tasks for
--   automatically refreshed Silver -> Gold aggregations.
-- =============================================================================

USE ROLE ECOM_DATA_ENGINEER;
USE WAREHOUSE ECOM_TRANSFORM_WH;
USE DATABASE ECOMMERCE_DB;
USE SCHEMA CURATED;

-- 1. Dynamic Table: Daily Sales & Margin Summary by Region and Category
CREATE OR REPLACE DYNAMIC TABLE DT_DAILY_SALES_SUMMARY
  TARGET_LAG = '10 minutes'
  WAREHOUSE = ECOM_TRANSFORM_WH
  COMMENT = 'Incrementally refreshed daily revenue, orders, and gross profit by region & category'
AS
SELECT
  o.ORDER_DATE,
  o.REGION,
  p.CATEGORY,
  COUNT(DISTINCT o.ORDER_ID)                                    AS TOTAL_ORDERS,
  COUNT(DISTINCT o.CUSTOMER_ID)                                 AS UNIQUE_CUSTOMERS,
  SUM(o.QUANTITY)                                               AS TOTAL_UNITS_SOLD,
  SUM(o.GROSS_AMOUNT)                                           AS GROSS_REVENUE,
  SUM(o.NET_AMOUNT)                                             AS NET_REVENUE,
  SUM(o.NET_AMOUNT - (p.UNIT_COST * o.QUANTITY))                AS GROSS_PROFIT,
  ROUND(AVG(o.NET_AMOUNT), 2)                                   AS AVG_ORDER_VALUE
FROM ECOMMERCE_DB.TRANSFORMED.TRF_ORDERS o
JOIN ECOMMERCE_DB.TRANSFORMED.TRF_PRODUCTS p
  ON o.PRODUCT_ID = p.PRODUCT_ID
WHERE o.ORDER_STATUS NOT IN ('CANCELLED', 'RETURNED')
GROUP BY o.ORDER_DATE, o.REGION, p.CATEGORY;

-- 2. Dynamic Table: Clickstream Conversion Funnel by UTM Source & Device
CREATE OR REPLACE DYNAMIC TABLE DT_MARKETING_FUNNEL
  TARGET_LAG = '15 minutes'
  WAREHOUSE = ECOM_TRANSFORM_WH
  COMMENT = 'Incrementally refreshed marketing funnel from flattened JSON clickstream events'
AS
SELECT
  EVENT_DATE,
  UTM_SOURCE,
  DEVICE_TYPE,
  COUNT(DISTINCT CASE WHEN EVENT_TYPE = 'PAGE_VIEW'        THEN SESSION_ID END) AS SESSIONS_VIEWED,
  COUNT(DISTINCT CASE WHEN EVENT_TYPE = 'ADD_TO_CART'      THEN SESSION_ID END) AS SESSIONS_CARTED,
  COUNT(DISTINCT CASE WHEN EVENT_TYPE = 'CHECKOUT_STARTED' THEN SESSION_ID END) AS SESSIONS_CHECKOUT,
  COUNT(DISTINCT CASE WHEN EVENT_TYPE = 'ORDER_COMPLETED'  THEN SESSION_ID END) AS SESSIONS_CONVERTED,
  ROUND(
    DIV0(
      COUNT(DISTINCT CASE WHEN EVENT_TYPE = 'ORDER_COMPLETED' THEN SESSION_ID END),
      COUNT(DISTINCT SESSION_ID)
    ) * 100, 2
  ) AS CONVERSION_RATE_PCT
FROM ECOMMERCE_DB.TRANSFORMED.TRF_ORDER_EVENTS_FLAT
GROUP BY EVENT_DATE, UTM_SOURCE, DEVICE_TYPE;

-- Monitor Dynamic Table refresh history:
-- SELECT * FROM TABLE(INFORMATION_SCHEMA.DYNAMIC_TABLE_REFRESH_HISTORY(NAME => 'ECOMMERCE_DB.CURATED.DT_DAILY_SALES_SUMMARY'));
