"""Checks the data quality rule table (silver.dq_rules) itself, not the data it checks.

The rules live as rows in a Delta table, so a typo there (a misspelled action, a duplicate
name) would only show up when a pipeline runs. This test catches those mistakes earlier.
"""

import pytest

# Skip the whole file (instead of failing) when pyspark is not installed.
# Databricks Connect brings pyspark, so the test runs wherever that is set up.
pytest.importorskip("pyspark")

# What a rule may do with a row that breaks it:
# warn = keep the row and record it, quarantine = move it to a quarantine table,
# drop = discard it, fail = stop the pipeline.
ACTIONS = {"warn", "quarantine", "drop", "fail"}
# The data quality dimension each rule belongs to, used for grouping in reports.
TAGS = {"completeness", "validity", "consistency", "uniqueness", "integrity"}


# Run the same test once per domain catalog: pytest makes two test cases from it.
# `spark` is a fixture from tests/conftest.py (a session against the Databricks workspace).
@pytest.mark.parametrize("catalog", ["dev_wealth", "dev_market"])
def test_rule_table_is_valid(spark, catalog: str) -> None:
    # Read the rule table into plain Python dicts, one per rule. It is small, so collect() is fine.
    rules = [row.asDict() for row in spark.read.table(f"{catalog}.silver.dq_rules").collect()]

    # Two rules with the same name would be ambiguous in results and quarantine records.
    names = [rule["name"] for rule in rules]
    assert len(names) == len(set(names)), "rule names must be unique in the domain"

    for rule in rules:
        # Only known values are allowed. The second argument of assert is the failure
        # message, so a failure names the rule that is wrong.
        assert rule["action"] in ACTIONS, rule["name"]
        assert rule["tag"] in TAGS, rule["name"]

        # A dq_<check> table is a validation table: a materialized view that works out an
        # is_valid flag per row for checks across tables (e.g. "every account has a customer").
        # See ADR 0013 and docs/data-model-silver.md.
        if rule["table_name"].startswith("dq_"):
            # A validation table reports; it cannot move rows.
            # So its rule only checks the is_valid column...
            assert rule["constraint"] == "is_valid", rule["name"]
            # ...and may only warn or stop the run, never quarantine or drop rows.
            assert rule["action"] in {"warn", "fail"}, rule["name"]
