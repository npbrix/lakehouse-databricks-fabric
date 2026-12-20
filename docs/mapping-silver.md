# Source-to-target mapping – bronze to silver

Source = bronze table in catalog <env>_<domain>. Target = silver table in the same catalog.
Rule = name of a data quality rule in the rule catalog [sql/quality/wealth_rules.sql](sql\quality\wealth_rules.sql), with its severity in brackets.

## Target: silver.transaction  <-  Source: bronze_core_banking.transactions (wealth)

| Silver column (target) | Bronze column (source)                       | Transformation        | Type          | Key | Rule (sql/quality/wealth_rules.sql)      |
|------------------------|----------------------------------------------|-----------------------|---------------|-----|---------------------------------------|
| transaction_id         | bronze_core_banking.transactions.transaction_id   | trim, upper case | STRING        | PK  | transaction_id_not_null (fail)        |
| account_id             | bronze_core_banking.transactions.account_id       | none             | BIGINT        | FK  | transaction_account_exists (warn)     |
| transaction_type       | bronze_core_banking.transactions.transaction_type | trim, lower case | STRING        |     | transaction_type_known (quarantine)   |
| security_id            | bronze_core_banking.transactions.security_id      | trim, upper case | STRING        | FK  | transaction_security_matches_type     |
| amount                 | bronze_core_banking.transactions.amount           | none             | DECIMAL(18,2) |     | transaction_amount_positive           |
| transaction_date       | bronze_core_banking.transactions.transaction_date | none             | DATE          |     | transaction_date_not_after_delivery   |
| _batch, _source_file, _ingested_at | bronze lineage columns (same names)   | none             |               |     |                                       |
| (not in silver)        | bronze_core_banking.transactions._rescued_data    | used by a rule, then dropped |  |     | transaction_no_rescued_data           |

Rows with the same transaction_id: the first is kept, the rest are dropped (exact duplicates).


# Same is needed for the other tables