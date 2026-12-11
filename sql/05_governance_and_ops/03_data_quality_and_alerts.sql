-- =============================================================================
-- 03_data_quality_and_alerts.sql
-- Purpose: Automated Data Quality Audit Logging & Snowflake Alerts
-- =============================================================================

USE ROLE ECOM_DATA_ENGINEER;
USE WAREHOUSE ECOM_TRANSFORM_WH;
USE DATABASE ECOMMERCE_DB;
USE SCHEMA GOVERNANCE;

-- 1. Data Quality Audit Log Table
CREATE OR REPLACE TABLE DQ_AUDIT_LOG (
  CHECK_ID       NUMBER AUTOINCREMENT,
  CHECK_TIME     TIMESTAMP_TZ DEFAULT CURRENT_TIMESTAMP(),
  CHECK_NAME     VARCHAR,
  TABLE_NAME     VARCHAR,
  FAILED_RECORDS NUMBER,
  STATUS         VARCHAR,
  DETAILS        VARCHAR
);

-- 2. Stored Procedure to run Silver & Gold Data Quality checks
CREATE OR REPLACE PROCEDURE SP_RUN_DQ_CHECKS()
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
DECLARE
  v_quarantine_cnt NUMBER;
  v_orphan_cnt     NUMBER;
  v_neg_rev_cnt    NUMBER;
BEGIN
  -- Check 1: Quarantined orders in the last 1 hour
  SELECT COUNT(*) INTO :v_quarantine_cnt
  FROM ECOMMERCE_DB.TRANSFORMED.TRF_ORDERS_QUARANTINE
  WHERE _QUARANTINED_AT >= DATEADD(HOUR, -1, CURRENT_TIMESTAMP());

  INSERT INTO ECOMMERCE_DB.GOVERNANCE.DQ_AUDIT_LOG (CHECK_NAME, TABLE_NAME, FAILED_RECORDS, STATUS, DETAILS)
  VALUES (
    'RECENT_QUARANTINED_ORDERS',
    'TRANSFORMED.TRF_ORDERS_QUARANTINE',
    :v_quarantine_cnt,
    IFF(:v_quarantine_cnt > 0, 'WARN', 'PASS'),
    'Orders quarantined in the last 60 minutes due to missing customer_id or invalid quantity'
  );

  -- Check 2: Orphan orders in FACT_ORDERS without a valid DIM_CUSTOMERS surrogate key
  SELECT COUNT(*) INTO :v_orphan_cnt
  FROM ECOMMERCE_DB.CURATED.FACT_ORDERS
  WHERE CUSTOMER_SK IS NULL;

  INSERT INTO ECOMMERCE_DB.GOVERNANCE.DQ_AUDIT_LOG (CHECK_NAME, TABLE_NAME, FAILED_RECORDS, STATUS, DETAILS)
  VALUES (
    'ORPHAN_CUSTOMER_SK',
    'CURATED.FACT_ORDERS',
    :v_orphan_cnt,
    IFF(:v_orphan_cnt > 0, 'FAIL', 'PASS'),
    'Fact rows missing SCD2 Customer Surrogate Key'
  );

  -- Check 3: Negative net revenue in FACT_ORDERS
  SELECT COUNT(*) INTO :v_neg_rev_cnt
  FROM ECOMMERCE_DB.CURATED.FACT_ORDERS
  WHERE NET_AMOUNT < 0;

  INSERT INTO ECOMMERCE_DB.GOVERNANCE.DQ_AUDIT_LOG (CHECK_NAME, TABLE_NAME, FAILED_RECORDS, STATUS, DETAILS)
  VALUES (
    'NEGATIVE_NET_AMOUNT',
    'CURATED.FACT_ORDERS',
    :v_neg_rev_cnt,
    IFF(:v_neg_rev_cnt > 0, 'FAIL', 'PASS'),
    'Fact rows with negative net revenue'
  );

  RETURN 'DQ Checks Complete';
END;
$$;

-- 3. Snowflake Alert: Fires whenever quarantined orders spike in the last hour
CREATE OR REPLACE ALERT ALERT_HIGH_QUARANTINE_RATE
  WAREHOUSE = ECOM_TRANSFORM_WH
  SCHEDULE = '60 MINUTE'
  IF (EXISTS (
    SELECT 1
    FROM ECOMMERCE_DB.TRANSFORMED.TRF_ORDERS_QUARANTINE
    WHERE _QUARANTINED_AT >= DATEADD(HOUR, -1, CURRENT_TIMESTAMP())
    HAVING COUNT(*) > 5
  ))
  THEN
    CALL ECOMMERCE_DB.GOVERNANCE.SP_RUN_DQ_CHECKS();

-- Enable the alert:
-- ALTER ALERT ECOMMERCE_DB.GOVERNANCE.ALERT_HIGH_QUARANTINE_RATE RESUME;
