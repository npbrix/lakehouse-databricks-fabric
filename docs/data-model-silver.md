## Conceptual model

### A customer owns no or many many accounts (o{ = 0 or many), and an account belongs to exactly one customer.
### An account has no or many accounts, and a transaction belongs to exactly one account.
### A security is traded in no or many transactions, and a transaction belongs to no or one security.
etc.


​```mermaid
erDiagram
    CUSTOMER    ||--o{ ACCOUNT      : owns
    ACCOUNT     ||--o{ TRANSACTION  : has
    SECURITY    |o--o{ TRANSACTION  : "is traded in"
    FUND        ||--|{ SECURITY     : "has share classes"
    SECURITY    ||--o{ PRICE        : "is priced by"
    ASSET_CLASS ||--o{ SECURITY     : classifies
​
```