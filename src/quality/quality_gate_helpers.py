"""HELPER MODULE, not run on its own.

Imported by the data pipelines: src/pipelines/silver_wealth.py, src/pipelines/silver_market.py.

Pipeline helpers that apply the silver quality rules from the table silver.dq_rules.

To be used across layers.

[DATABRICKS BEST PRACTICE] Follows Databricks "Expectation recommendations and advanced
patterns": the rules live in a Delta table apart from the pipeline code and are applied with
expect_all, invalid rows are quarantined with a private table and the flag is_quarantined,
and rules that need a join or an aggregation are validation tables (materialized views with
an expectation).

"""