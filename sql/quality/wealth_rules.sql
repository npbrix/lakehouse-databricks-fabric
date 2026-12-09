-- Data quality rules of the wealth domain - rule catalog.
--
-- [DATABRICKS BEST PRACTICE] "Portable and reusable expectations": the rules live in a Delta
-- table apart from the pipeline code. The pipeline reads them with spark.read.table and applies
-- them with expect_all. Same columns as Databricks' example (name, constraint, tag), plus
-- table_name, action and description.
-- Run by the job task load_quality_rules before the pipeline (resources/jobs.yml).
-- :catalog is a parameter, e.g. dev_wealth.
--
--  name         unique in the domain; the expectation name in the event log
--  table_name   silver table the rule checks, or dq_<check> for a validation table
--  constraint   SQL boolean that is TRUE for a good row; no subqueries, no other tables
--  tag          data quality dimension: completeness, validity, consistency, uniqueness, integrity
--  action       warn (keep and count), quarantine (move to <table>_quarantine),
--               drop (remove and count) or fail (stop the update)
--  description  why the rule exists, in the business's words
--
-- constraint and description use double quotes, so they can contain single quotes.

CREATE OR REPLACE TABLE IDENTIFIER(:catalog || '.silver.dq_rules') (
  name         STRING NOT NULL COMMENT 'Unique rule name, the expectation name in the event log',
  table_name   STRING NOT NULL COMMENT 'Silver table the rule checks, or dq_<check> for a validation table',
  `constraint` STRING NOT NULL COMMENT 'SQL condition that is true for a good row',
  tag          STRING NOT NULL COMMENT 'Data quality dimension',
  action       STRING NOT NULL COMMENT 'warn, quarantine, drop or fail',
  description  STRING NOT NULL COMMENT 'Why the rule exists'
)
COMMENT 'Data quality rules of the wealth domain. Owner: wealth_team. Source: sql/quality/wealth_rules.sql';

INSERT INTO IDENTIFIER(:catalog || '.silver.dq_rules') VALUES
  -- customer
  ('customer_id_not_null', 'customer', "customer_id IS NOT NULL", 'completeness', 'fail',
   "The key. Without it the upsert cannot work, so the extract is broken."),
  ('customer_updated_at_not_null', 'customer', "updated_at IS NOT NULL", 'completeness', 'quarantine',
   "updated_at decides which version is newest."),
  ('customer_email_valid', 'customer', "email LIKE '%_@_%._%'", 'validity', 'quarantine',
   "Customers are contacted by email."),
  ('customer_risk_profile_known', 'customer', "risk_profile IN ('low', 'medium', 'high')", 'validity', 'quarantine',
   "The risk profile decides which products a customer may buy."),
  -- account
  ('account_id_not_null', 'account', "account_id IS NOT NULL", 'completeness', 'fail',
   "The key. Without it the upsert cannot work, so the extract is broken."),
  ('account_type_known', 'account', "account_type IN ('pension', 'investment', 'savings')", 'validity', 'quarantine',
   "Reports group accounts by type."),
  ('account_opened_not_in_future', 'account', "opened_date <= to_date(_file_modified_at)", 'consistency', 'quarantine',
   "An account cannot be opened after the file was delivered."),
  -- transaction
  ('transaction_id_not_null', 'transaction', "transaction_id IS NOT NULL", 'completeness', 'fail',
   "The key. Without it duplicates cannot be removed."),
  ('transaction_amount_positive', 'transaction', "amount > 0", 'validity', 'quarantine',
   "The direction is in transaction_type, so the amount is always positive."),
  ('transaction_type_known', 'transaction', "transaction_type IN ('deposit', 'withdrawal', 'buy', 'sell')", 'validity', 'quarantine',
   "Net deposits and holdings are calculated per transaction type."),
  ('transaction_security_matches_type', 'transaction', "(transaction_type IN ('buy', 'sell')) = (security_id IS NOT NULL)", 'consistency', 'quarantine',
   "Buys and sells need a security; deposits and withdrawals must not have one."),
  ('transaction_date_not_after_delivery', 'transaction', "transaction_date <= to_date(_file_modified_at)", 'consistency', 'quarantine',
   "A transaction cannot happen after the file that contains it was delivered."),
  ('transaction_no_rescued_data', 'transaction', "_rescued_data IS NULL", 'validity', 'quarantine',
   "Values that did not fit the bronze contract (ADR 0002) are not trusted in silver."),
  -- validation tables: the query is in src/pipelines/silver_wealth.py, the rule is here
  ('account_customer_exists', 'dq_account_customer_exists', "is_valid", 'integrity', 'warn',
   "Every account belongs to a customer. Gold links orphans to an unknown member."),
  ('transaction_account_exists', 'dq_transaction_account_exists', "is_valid", 'integrity', 'warn',
   "Every transaction belongs to an account. Gold links orphans to an unknown member."),
  ('no_transaction_after_customer_deleted', 'dq_no_transaction_after_customer_deleted', "is_valid", 'consistency', 'warn',
   "A deleted customer must not get new transactions."),
  ('customer_id_unique', 'dq_customer_id_unique', "is_valid", 'uniqueness', 'fail',
   "AUTO CDC keeps one row per key. A second row means a bug in the pipeline."),
  ('account_id_unique', 'dq_account_id_unique', "is_valid", 'uniqueness', 'fail',
   "AUTO CDC keeps one row per key. A second row means a bug in the pipeline."),
  ('transaction_id_unique', 'dq_transaction_id_unique', "is_valid", 'uniqueness', 'fail',
   "Duplicates are only removed within 7 days. A file sent again later would create a second row, and gold would count the transaction twice."),
  ('transaction_rows_reconciled', 'dq_transaction_rows_reconciled', "is_valid", 'completeness', 'fail',
   "No row may disappear without a trace: per batch, bronze rows = silver rows + quarantined rows + removed exact duplicates.");