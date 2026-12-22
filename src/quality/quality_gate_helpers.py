"""HELPER MODULE, not run on its own.

Imported by the data pipelines: src/pipelines/silver_wealth.py, src/pipelines/silver_market.py.

Pipeline helpers that apply the silver quality rules from the table dq.rules.

To be used across layers.

[DATABRICKS BEST PRACTICE] Follows Databricks "Expectation recommendations and advanced
patterns": the rules live in a Delta table apart from the pipeline code and are applied with
expect_all, invalid rows are quarantined with a private table and the flag is_quarantined,
and rules that need a join or an aggregation are validation tables (materialized views with
an expectation).

"""

from pyspark import pipelines as dp
from pyspark.sql import DataFrame, SparkSession
from pyspark.sql import functions as f

from quality.rule_helpers import ACTIONS, get_rules, quarantine_sql

EXPECATION_BY_ACTION = {
    "warn": dp.expect_all,
    "quarantine": dp.expect_all,
    "drop": dp.expect_all_or_drop,
    "fail": dp.expect_all_or_fail,
}

# Create the spark session.
def spark() -> SparkSession:
    return SparkSession.builder.getOrCreate()

# Load the quality rules from the Delta table - read once when the pipeline starts.
def load_rules(catalog: str) -> list[dict]:
    """All quality rules of a given domain - reads the domains rules each time the dp starts"""
    return [row.asDict() for row in spark().read.table(f"{catalog}.dq.rules").collect()]

def with_expectations(rules: list[dict], table_name: str):
    """Decorator that applies the rules for one table to a pipeline function as an expectation with a specific action."""
    def decorate(func):
        for a in ACTIONS:
            table_rules = get_rules(rules, table_name, a)
            if table_rules:
                func = EXPECATION_BY_ACTION[a](table_rules)(func)
        return func
    return decorate

def define_quality_gate(table: str, read_source, rules: list[dict]) -> None:
    """Define a quality gate for one table.

    The quality gate is a pipeline function that reads the source table, applies the rules
    and returns the valid rows. Invalid rows are quarantined in a private table with the
    flag is_quarantined = true.

    Create columns _checked, _valid, _quarantine for a given table"""

    quarantine_rules = get_rules(rules, table, "quarantine")

    @dp.table(name=f"{table}_checked", private=True, partition_cols=["is_quarantined"])
    @with_expectations(rules, table)
    def chcked() -> DataFrame:
        return read_source().withColumn("is_quarantined", f.expr(quarantine_sql(quarantine_rules)))

    @dp.temporary_view(name=f"{table}_valid")
    def valid() -> DataFrame:
        return(
            spark()
            .readStream.table(f"{table}_checked")
            .filter("NOT is_quarantined")
            .drop("is_quarantined","_rescued_data")
        )

    @dp.table(
        name=f"silver.{table}_quarantine",
        comment=f"Rows that broke a quarantine rule for silver.{table}.Rules: dq.rules",
        table_properties={"lakehouse.layer": "silver", "lakehouse.quarantine_for": table},
    )
    def quarantine() -> DataFrame:
        return(
            spark()
            .readStream.table(f"{table}_checked")
            .filter("is_quarantined")
            .withColumn("_quarantined_at", f.current_timestamp())
        )

def define_check(name: str, query:str, rules: list[dict]) -> None:
    """Register a quality check for a given query and rules.
    Create a validation table for rules across tables"""
    table_name = f"dq_{name}"
    if not any(rule["table_name"] == table_name for rule in rules):
        raise ValueError(f"No rule for {table_name} in dq.rules")

    @dp.materialized_view(
        name=f"silver.{table_name}",
        comment=f"Validation table for rule {name}. see rules: dq.rules.",
        table_properties={"lakehouse.layer": "silver"},
    )
    @with_expectations(rules, table_name)
    def check_view() -> DataFrame:
        return spark().sql(query)