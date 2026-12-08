## core_banking.transactions (event)

| Property              | Finding                                                             |
|-----------------------|---------------------------------------------------------------------|
| Business key          | transaction_id (proved: distinct keys = rows - exact duplicates)    |
| Delivery              | Only new events, one file per day                                   |
| Change timestamp      | None - events never change                                          |
| Deletes               | None                                                                |
| Late data             | Yes: batch 2 contains 4 transactions dated the day before           |
| Schema changes        | None so far                                                         |
| Quality issues        | 5 exact duplicates and 3 amounts <= 0 per batch; 1 unknown account  |
| Decision              | Append-only, dedupe on transaction_id, quarantine invalid rows      |


## core_banking.customers (master data)

| Property              | Finding                                                                      |
|-----------------------|------------------------------------------------------------------------------|
| Business key          | customer_id (query 4: several rows per id are versions, not duplicates)      |
| Delivery              | Batch 1 = all 100 customers; later batches = only changed, deleted and new   |
| Change timestamp      | updated_at, grows with each extract (query 4: max(updated_at))               |
| Deletes               | Soft delete: is_deleted = true; batch 2 deletes 2 customers (query 4)        |
| Late data             | Not seen; an older version arriving late must not overwrite a newer one      |
| Schema changes        | None so far (query 11 pattern: _rescued_data IS NOT NULL = 0)                |
| Quality issues        | None found (query 6 pattern: no NULL keys or updated_at)                     |
| Decision              | Upsert on customer_id ordered by updated_at (SCD 1); keep deleted rows       |

## legacy_accounts.accounts (master data)

| Property              | Finding                                                                      |
|-----------------------|------------------------------------------------------------------------------|
| Business key          | account_id (unique per batch; query 2 pattern on account_id)                 |
| Delivery              | CSV. Batch 1 = 101 accounts; later = accounts of changed and new customers   |
| Change timestamp      | None. Only the batch number (file path) shows which version is newer         |
| Deletes               | No signal: accounts of deleted customers are simply not delivered again      |
| Late data             | Not seen                                                                     |
| Schema changes        | None so far                                                                  |
| Quality issues        | Account 999990 has no customer_id (query 10, first part)                     |
| Decision              | Upsert on account_id ordered by _batch (SCD 1); orphan kept with a warning   |
|                       | Risk: an old file loaded later overwrites -> ask the source for a timestamp  |

## investment_system.securities (master data)

| Property              | Finding                                                                      |
|-----------------------|------------------------------------------------------------------------------|
| Business key          | security_id (query 2 pattern on security_id)                                 |
| Delivery              | Batch 1 = full list (10); later = only changes (batch 2: 2 rows)             |
| Change timestamp      | updated_at                                                                   |
| Deletes               | None                                                                         |
| Late data             | Not seen                                                                     |
| Schema changes        | None so far                                                                  |
| Quality issues        | None. Fund umbrellas have no ISIN and no currency by design (query 6)        |
| Hierarchy             | Share classes point to their fund via parent_security_id (query 6, 7)        |
| Changes seen          | SEC005 CORP_BOND -> COVERED_BOND; new share class SEC009 (query 7)           |
| Decision              | Upsert on security_id ordered by updated_at (SCD 1); history in gold (SCD 2) |

## business_reference.asset_class_mapping (reference data)

| Property              | Finding                                                                      |
|-----------------------|------------------------------------------------------------------------------|
| Business key          | instrument_type (7 rows, 7 distinct)                                         |
| Delivery              | CSV maintained by the business, full file; only delivered in batch 1 (q 1)  |
| Change timestamp      | None - each delivery replaces the whole mapping                              |
| Deletes               | A line removed from the file must disappear                                  |
| Schema changes        | None                                                                         |
| Quality issues        | SHARECLASS has no asset class: inherited from its fund                       |
| Decision              | Full replacement: silver = newest delivery only                              |

## price_partner.prices (event)

| Property              | Finding                                                                      |
|-----------------------|------------------------------------------------------------------------------|
| Business key          | security_id + price_date (query 5: no repeats)                               |
| Delivery              | CSV, one close price per traded security per day: 8 in batch 1, 9 in batch 2 |
| Change timestamp      | None                                                                         |
| Deletes               | None                                                                         |
| Late data             | Not seen; a corrected price would arrive as a new row for the same key       |
| Schema changes        | currency column added in batch 2 (query 11); close_price renamed in batch 3  |
| Quality issues        | No prices on fund umbrellas (correct); batch 1 prices have no currency       |
| Decision              | Append, drop exact duplicates; flag two prices for the same key (check)      |