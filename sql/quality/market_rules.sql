-- Data quality rules of the market domain. See wealth_rules.sql for the columns and actions.
-- :catalog is a parameter, e.g. dev_market.

CREATE OR REPLACE TABLE IDENTIFIER(:catalog || '.silver.dq_rules') (
  name         STRING NOT NULL COMMENT 'Unique rule name, the expectation name in the event log',
  table_name   STRING NOT NULL COMMENT 'Silver table the rule checks, or dq_<check> for a validation table',
  `constraint` STRING NOT NULL COMMENT 'SQL condition that is true for a good row',
  tag          STRING NOT NULL COMMENT 'Data quality dimension',
  action       STRING NOT NULL COMMENT 'warn, quarantine, drop or fail',
  description  STRING NOT NULL COMMENT 'Why the rule exists'
)
COMMENT 'Data quality rules of the market domain. Owner: market_team. Source: sql/quality/market_rules.sql';

INSERT INTO IDENTIFIER(:catalog || '.silver.dq_rules') VALUES
  -- security
  ('security_id_not_null', 'security', "security_id IS NOT NULL", 'completeness', 'fail',
   "The key. Without it the upsert cannot work, so the extract is broken."),
  ('security_isin_unless_fund_umbrella', 'security', "isin IS NOT NULL OR instrument_type IN ('EQUITY_FUND', 'BOND_FUND')", 'completeness', 'quarantine',
   "Everything that is traded has an ISIN. Only fund umbrellas have none."),
  ('security_currency_unless_fund_umbrella', 'security', "currency IS NOT NULL OR instrument_type IN ('EQUITY_FUND', 'BOND_FUND')", 'completeness', 'quarantine',
   "Prices and holdings need a currency. Only fund umbrellas have none."),
  ('security_parent_only_for_share_class', 'security', "(instrument_type = 'SHARECLASS') = (parent_security_id IS NOT NULL)", 'consistency', 'quarantine',
   "A share class belongs to a fund; other securities have no parent."),
  -- price
  ('price_key_not_null', 'price', "security_id IS NOT NULL AND price_date IS NOT NULL", 'completeness', 'fail',
   "The key is security_id + price_date. Without it duplicates cannot be removed."),
  ('price_close_price_positive', 'price', "close_price > 0", 'validity', 'quarantine',
   "Holdings are valued with the close price. A missing or zero price gives wrong values."),
  ('price_no_rescued_data', 'price', "_rescued_data IS NULL", 'validity', 'quarantine',
   "Values that did not fit the bronze contract (ADR 0002) are not trusted in silver."),
  -- asset_class_mapping
  ('mapping_instrument_type_not_null', 'asset_class_mapping', "instrument_type IS NOT NULL", 'completeness', 'drop',
   "An empty line in the business's CSV file. The mapping is replaced as a whole on every delivery, so dropping it loses nothing."),
  -- validation tables: the query is in src/pipelines/silver_market.py, the rule is here
  ('security_instrument_type_mapped', 'dq_security_instrument_type_mapped', "is_valid", 'integrity', 'warn',
   "A new instrument type without a mapping would get no asset class in reports."),
  ('share_class_parent_is_fund', 'dq_share_class_parent_is_fund', "is_valid", 'integrity', 'warn',
   "The parent of a share class must be a fund umbrella in the same table."),
  ('price_security_exists', 'dq_price_security_exists', "is_valid", 'integrity', 'warn',
   "A price for an unknown security cannot be used."),
  ('price_not_on_fund_umbrella', 'dq_price_not_on_fund_umbrella', "is_valid", 'consistency', 'warn',
   "Fund umbrellas are not traded; only their share classes have prices."),
  ('price_currency_matches_security', 'dq_price_currency_matches_security', "is_valid", 'consistency', 'warn',
   "A price in another currency than the security would value holdings wrongly. The partner only sends a currency from batch 2, so a missing currency is accepted."),
  ('one_price_per_security_per_day', 'dq_one_price_per_security_per_day', "is_valid", 'uniqueness', 'warn',
   "Two prices for the same day means a correction that silver did not apply."),
  ('security_id_unique', 'dq_security_id_unique', "is_valid", 'uniqueness', 'fail',
   "AUTO CDC keeps one row per key. A second row means a bug in the pipeline.");