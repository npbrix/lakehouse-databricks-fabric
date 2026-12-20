# 0013 – Data quality rules in a Delta table

Status: accepted

## Context
Silver needs about 35 quality rules agreed with the business. The pipeline must apply them,
and the business must be able to see which rules apply to each table and how often they fail.

## Decision
One rule table per domain, <env>_<domain>.dq.rules, as in Databricks' "portable and
reusable expectations" pattern: name, constraint and tag, plus table_name, action and
description. The table is built from sql/quality/<domain>_rules.sql by a job task before the
pipeline runs. The pipeline reads it with spark.read.table and applies the rules with
expect_all. Rules across tables or rows are materialized views in the pipeline code with an
is_valid column; their expectation is a row in the same table.

The table has its own schema, dq, in each domain catalog.
The rules cover bronze, silver and gold, so the table belongs to the domain and not to one layer. Databricks shows the pattern but does not say which schema to use: this is a project choice.

## Alternatives
- Rules in a Python module: Databricks' other documented option. Simplest code, but the
  business needs a copy in a document that must be kept in sync by hand.
- Rules in YAML files: not a Databricks pattern; needs our own parser and validation.
- DQX (Databricks Labs): more features, but a Labs project and one more dependency.

## Consequences
- One source of truth: the business reads the table, and the event log metrics join to it
  on the rule name.
- Changes go through pull requests, because only the job writes the table.
- The pipeline reads the rules when it starts, so a changed rule takes effect on the next update.