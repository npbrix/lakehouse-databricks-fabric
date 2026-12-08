# Requirements (high level)

Agreed with: wealth_team and market_team (assumed, as at a customer)

| # | Business question / KPI         | Definition                                   | Users             | Freshness | Sources                          |
|---|---------------------------------|----------------------------------------------|-------------------|-----------|----------------------------------|
| 1 | Holding value per customer      | units x latest close price, in DKK           | Advisors          | Daily     | transactions, prices, securities |
| 2 | Net deposits per month          | deposits - withdrawals                       | Management        | Daily     | transactions, accounts           |
| 3 | Split of holdings by asset class| holding value per house asset class          | Investment office | Daily     | securities, asset_class_mapping  |
| 4 | Customers per risk profile      | count of active (not deleted) customers      | Compliance        | Daily     | customers                        |

## Out of scope
- Intraday prices, FX conversion (prices are used in their own currency until session 5).

## Non-functional
- History: changes to customers and securities must be traceable (SCD 2 in gold).
- No row may disappear without a trace (quarantine + reconciliation).