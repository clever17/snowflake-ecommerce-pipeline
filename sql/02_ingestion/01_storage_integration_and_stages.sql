-- =============================================================================
-- 01_storage_integration_and_stages.sql
-- Purpose: Configure File Formats and Snowflake Internal Stage
--          (Optional AWS S3 External Stage included at bottom for reference)
-- =============================================================================

USE ROLE ECOM_DATA_ENGINEER;
USE WAREHOUSE ECOM_INGEST_WH;
USE DATABASE ECOMMERCE_DB;
USE SCHEMA RAW;

-- 1. File Formats (CSV for structured entities, JSON for clickstream/events)
CREATE OR REPLACE FILE FORMAT ECOMMERCE_DB.RAW.FF_CSV_STANDARD
  TYPE = 'CSV'
  FIELD_DELIMITER = ','
  SKIP_HEADER = 1
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  NULL_IF = ('', 'NULL', 'null')
  EMPTY_FIELD_AS_NULL = TRUE
  ERROR_ON_COLUMN_COUNT_MISMATCH = FALSE
  COMMENT = 'Standard CSV format for customers, products, and orders';

CREATE OR REPLACE FILE FORMAT ECOMMERCE_DB.RAW.FF_JSON_NDJSON
  TYPE = 'JSON'
  STRIP_OUTER_ARRAY = FALSE
  IGNORE_UTF8_ERRORS = TRUE
  COMMENT = 'Newline-delimited JSON format for semi-structured event payloads';

-- 2. Snowflake Internal Stage (Primary)
CREATE OR REPLACE STAGE ECOMMERCE_DB.RAW.STG_INTERNAL_ECOMMERCE
  DIRECTORY = (ENABLE = TRUE)
  COMMENT = 'Internal Snowflake stage for raw e-commerce CSV & JSON files';

-- =============================================================================
-- How to upload your local files from sample_data/ into STG_INTERNAL_ECOMMERCE:
--
-- Option A (Snowsight UI):
--   Data -> Databases -> ECOMMERCE_DB -> RAW -> Stages -> STG_INTERNAL_ECOMMERCE
--   Click "+ Files" and upload into folders: customers/, products/, orders/, events/
--
-- Option B (SnowSQL / Snowflake CLI):
--   PUT file://sample_data/customers/*.csv @ECOMMERCE_DB.RAW.STG_INTERNAL_ECOMMERCE/customers/ AUTO_COMPRESS=TRUE;
--   PUT file://sample_data/products/*.csv  @ECOMMERCE_DB.RAW.STG_INTERNAL_ECOMMERCE/products/  AUTO_COMPRESS=TRUE;
--   PUT file://sample_data/orders/*.csv    @ECOMMERCE_DB.RAW.STG_INTERNAL_ECOMMERCE/orders/    AUTO_COMPRESS=TRUE;
--   PUT file://sample_data/events/*.json   @ECOMMERCE_DB.RAW.STG_INTERNAL_ECOMMERCE/events/    AUTO_COMPRESS=TRUE;
-- =============================================================================

-- Verify uploaded files:
LIST @ECOMMERCE_DB.RAW.STG_INTERNAL_ECOMMERCE;

-- =============================================================================
-- OPTIONAL: AWS S3 External Stage (uncomment if you later connect AWS S3)
-- =============================================================================
/*
USE ROLE ACCOUNTADMIN;

CREATE OR REPLACE STORAGE INTEGRATION S3_ECOMMERCE_INT
  TYPE = EXTERNAL_STAGE
  STORAGE_PROVIDER = 'S3'
  ENABLED = TRUE
  STORAGE_AWS_ROLE_ARN = 'arn:aws:iam::<AWS_ACCOUNT_ID>:role/<IAM_ROLE_NAME>'
  STORAGE_ALLOWED_LOCATIONS = ('s3://<S3_BUCKET_NAME>/ecommerce/raw/');

DESC INTEGRATION S3_ECOMMERCE_INT;
GRANT USAGE ON INTEGRATION S3_ECOMMERCE_INT TO ROLE ECOM_DATA_ENGINEER;

USE ROLE ECOM_DATA_ENGINEER;
CREATE OR REPLACE STAGE ECOMMERCE_DB.RAW.STG_S3_ECOMMERCE
  STORAGE_INTEGRATION = S3_ECOMMERCE_INT
  URL = 's3://<S3_BUCKET_NAME>/ecommerce/raw/';
*/
