-- =============================================================================
-- 01_databases_schemas_warehouses.sql
-- Purpose: Create Database, Medallion Schemas, Warehouses, and Resource Monitor
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- 1. Resource Monitor to prevent unexpected credit burn
CREATE OR REPLACE RESOURCE MONITOR ECOM_CREDIT_MONITOR
  WITH CREDIT_QUOTA = 50
  FREQUENCY = MONTHLY
  START_TIMESTAMP = IMMEDIATELY
  TRIGGERS
    ON 75 PERCENT DO NOTIFY
    ON 90 PERCENT DO SUSPEND
    ON 100 PERCENT DO SUSPEND_IMMEDIATE;

-- 2. Virtual Warehouses (separated by workload for cost attribution & isolation)
CREATE OR REPLACE WAREHOUSE ECOM_INGEST_WH
  WAREHOUSE_SIZE = 'XSMALL'
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE
  INITIALLY_SUSPENDED = TRUE
  RESOURCE_MONITOR = ECOM_CREDIT_MONITOR
  COMMENT = 'Warehouse for COPY INTO / manual ingestion tasks';

CREATE OR REPLACE WAREHOUSE ECOM_TRANSFORM_WH
  WAREHOUSE_SIZE = 'SMALL'
  AUTO_SUSPEND = 60
  AUTO_RESUME = TRUE
  INITIALLY_SUSPENDED = TRUE
  RESOURCE_MONITOR = ECOM_CREDIT_MONITOR
  COMMENT = 'Warehouse for Streams, Tasks, Dynamic Tables, and Snowpark jobs';

CREATE OR REPLACE WAREHOUSE ECOM_BI_WH
  WAREHOUSE_SIZE = 'XSMALL'
  MAX_CLUSTER_COUNT = 2
  MIN_CLUSTER_COUNT = 1
  SCALING_POLICY = 'STANDARD'
  AUTO_SUSPEND = 120
  AUTO_RESUME = TRUE
  INITIALLY_SUSPENDED = TRUE
  RESOURCE_MONITOR = ECOM_CREDIT_MONITOR
  COMMENT = 'Multi-cluster warehouse for BI / Analyst queries';

-- 3. Database & Medallion Architecture Schemas
CREATE OR REPLACE DATABASE ECOMMERCE_DB
  DATA_RETENTION_TIME_IN_DAYS = 7
  COMMENT = 'End-to-End E-Commerce Data Platform';

CREATE OR REPLACE SCHEMA ECOMMERCE_DB.RAW
  COMMENT = 'Bronze Layer: Append-only raw data landed via Snowpipe / Stages';

CREATE OR REPLACE SCHEMA ECOMMERCE_DB.TRANSFORMED
  COMMENT = 'Silver Layer: Cleaned, deduplicated, flattened, SCD Type 2 tables';

CREATE OR REPLACE SCHEMA ECOMMERCE_DB.CURATED
  COMMENT = 'Gold Layer: Star Schema (Facts/Dims), Dynamic Tables, and KPI Views';

CREATE OR REPLACE SCHEMA ECOMMERCE_DB.GOVERNANCE
  COMMENT = 'Security & Observability: Masking Policies, Row Access Policies, Tags, DQ Logs';
