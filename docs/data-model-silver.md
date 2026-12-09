## Conceptual model

#### A customer owns no or many many accounts (o{ = 0 or many), and an account belongs to exactly one customer.
#### An account has no or many accounts, and a transaction belongs to exactly one account.
#### A security is traded in no or many transactions, and a transaction belongs to no or one security.
#### etc.

```mermaid
erDiagram
    CUSTOMER    ||--o{ ACCOUNT      : owns
    ACCOUNT     ||--o{ TRANSACTION  : has
    SECURITY    |o--o{ TRANSACTION  : "is traded in"
    FUND        ||--|{ SECURITY     : "has share classes"
    SECURITY    ||--o{ PRICE        : "is priced by"
    ASSET_CLASS ||--o{ SECURITY     : classifies
```




## Logical model – wealth (catalog <env>_wealth, schema silver)

```mermaid
erDiagram
    customer ||--o{ account : owns
    account  ||--o{ transaction : has
    customer {
        bigint customer_id PK
        string name
        string email
        string city
        string risk_profile
        boolean is_deleted
        timestamp updated_at
    }
    account {
        bigint account_id PK
        bigint customer_id FK
        string account_type
        date opened_date
    }
    transaction {
        string transaction_id PK
        bigint account_id FK
        string transaction_type
        string security_id "FK to market.security"
        decimal amount
        date transaction_date
    }
```



| Table       | Key            | Data type   | Load pattern                       | Source(s)                         |
|-------------|----------------|-------------|------------------------------------|-----------------------------------|
| customer    | customer_id    | master data | upsert, newest updated_at wins     | core_banking.customers            |
| account     | account_id     | master data | upsert, newest delivery wins       | legacy_accounts.accounts          |
| transaction | transaction_id | event       | append, duplicates removed         | core_banking.transactions         |



## Logical model – market (catalog <env>_market, schema silver)


```mermaid
erDiagram
    security ||--o{ security : "parent of"
    security ||--o{ price : "is priced by"
    asset_class_mapping ||--o{ security : classifies
    security {
        string security_id PK
        string isin
        string name
        string instrument_type FK
        string issuer
        string parent_security_id FK
        string currency
        timestamp updated_at
    }
    price {
        string security_id PK
        date price_date PK
        decimal close_price
        string currency
    }
    asset_class_mapping {
        string instrument_type PK
        string asset_class
        string asset_sub_class
    }
```


| Table               | Key                      | Data type      | Load pattern                     | Source(s)                              |
|---------------------|--------------------------|----------------|----------------------------------|----------------------------------------|
| security            | security_id              | master data    | upsert, newest updated_at wins   | investment_system.securities           |
| price               | security_id + price_date | event          | append, exact duplicates removed | price_partner.prices                   |
| asset_class_mapping | instrument_type          | reference data | full replacement                 | business_reference.asset_class_mapping |

All silver tables also keep the lineage columns from bronze: _source_system, _source_file, _batch, _ingested_at.
Cross-domain: transaction.security_id points to market.security. It is checked in gold, not in silver.




## Physical model – Databricks (Unity Catalog, Delta)

| Full name                                   | Object type                         | Load                         | Key (not enforced)         | Properties                    |
|---------------------------------------------|-------------------------------------|------------------------------|----------------------------|-------------------------------|
| <env>_wealth.silver.customer                | streaming table, AUTO CDC target    | SCD 1, sequence_by updated_at | customer_id                | CDF on                        |
| <env>_wealth.silver.account                 | streaming table, AUTO CDC target    | SCD 1, sequence_by _batch     | account_id                 | CDF on                        |
| <env>_wealth.silver.transaction             | streaming table                     | append, dedupe 7 days         | transaction_id             | CDF on                        |
| <env>_market.silver.security                | streaming table, AUTO CDC target    | SCD 1, sequence_by updated_at | security_id                | CDF on                        |
| <env>_market.silver.price                   | streaming table                     | append, exact dedupe          | security_id, price_date    | CDF on                        |
| <env>_market.silver.asset_class_mapping     | materialized view                   | full replacement              | instrument_type            |                               |
| <env>_<domain>.silver.<table>_quarantine    | streaming table                     | append                        | -                          | column _failed_rules          |
| <env>_<domain>.silver.dq_<check_name>       | materialized view                   | full recompute                | -                          | column is_valid               |

Data types: Delta types from the logical model; amounts DECIMAL(18,2), timestamps in UTC.
Keys are not enforced by Delta: uniqueness comes from AUTO CDC / dedupe and is checked by rules.
No partitioning or clustering: the tables are small. Liquid clustering on the key is the first step if they grow.
All tables are created by the Lakeflow pipeline of the domain, never by hand.


## Physical ERD – wealth (<env>_wealth.silver)
#### Mermaid does not allow column names to start with _, therefor the lineage columns stand as comments.

```mermaid
erDiagram
    customer ||--o{ account : owns
    account  ||--o{ transaction : has
    customer ||..o{ customer_quarantine : "rejected rows"
    account ||..o{ account_quarantine : "rejected rows"
    transaction ||..o{ transaction_quarantine : "rejected rows"
    customer {
        BIGINT customer_id PK "AUTO CDC key"
        STRING name
        STRING email
        STRING city
        STRING risk_profile
        BOOLEAN is_deleted "soft delete"
        TIMESTAMP updated_at "sequence_by, UTC"
        STRING lineage "_source_system, _source_file, _batch, _ingested_at"
    }
    account {
        BIGINT account_id PK "AUTO CDC key"
        BIGINT customer_id FK "not enforced"
        STRING account_type
        DATE opened_date
        STRING lineage "_source_system, _source_file, _batch (sequence_by), _ingested_at"
    }
    transaction {
        STRING transaction_id PK "deduplicated"
        BIGINT account_id FK "not enforced"
        STRING transaction_type
        STRING security_id FK "market.silver.security, checked in gold"
        DECIMAL amount "DECIMAL(18,2)"
        DATE transaction_date
        STRING lineage "_source_system, _source_file, _batch, _ingested_at"
    }
    customer_quarantine {
        STRING all_columns "same columns as customer, incl. _rescued_data"
        ARRAY failed_rules "_failed_rules: names of broken rules"
        TIMESTAMP quarantined_at "_quarantined_at"
    }
    account_quarantine {
        STRING all_columns "same columns as account, incl. _rescued_data"
        ARRAY failed_rules "_failed_rules: names of broken rules"
        TIMESTAMP quarantined_at "_quarantined_at"
    }
    transaction_quarantine {
        STRING all_columns "same columns as transaction, incl. _rescued_data"
        ARRAY failed_rules "_failed_rules: names of broken rules"
        TIMESTAMP quarantined_at "_quarantined_at"
    }
```



## Physical ERD – market (<env>_market.silver)

```mermaid
erDiagram
    security ||--o{ security : "parent of"
    security ||--o{ price : "is priced by"
    asset_class_mapping ||--o{ security : classifies
    security ||..o{ security_quarantine : "rejected rows"
    price ||..o{ price_quarantine : "rejected rows"
    security_quarantine {
        STRING all_columns "same columns as security, incl. _rescued_data"
        ARRAY failed_rules "_failed_rules: names of broken rules"
        TIMESTAMP quarantined_at "_quarantined_at"
    }
    price_quarantine {
        STRING all_columns "same columns as price, incl. _rescued_data"
        ARRAY failed_rules "_failed_rules: names of broken rules"
        TIMESTAMP quarantined_at "_quarantined_at"
    }
    security {
        STRING security_id PK "AUTO CDC key"
        STRING isin
        STRING name
        STRING instrument_type FK "to asset_class_mapping, not enforced"
        STRING issuer
        STRING parent_security_id FK "self reference, not enforced"
        STRING currency
        TIMESTAMP updated_at "sequence_by, UTC"
        STRING lineage "_source_system, _source_file, _batch, _ingested_at"
    }
    price {
        STRING security_id PK
        DATE price_date PK
        DECIMAL close_price "DECIMAL(18,4)"
        STRING currency "from batch 2"
        STRING lineage "_source_system, _source_file, _batch, _ingested_at"
    }
    asset_class_mapping {
        STRING instrument_type PK "materialized view"
        STRING asset_class
        STRING asset_sub_class
        STRING lineage "_source_file, _batch"
    }
```

Keys are not enforced: uniqueness comes from AUTO CDC / dedupe and is checked by rules.