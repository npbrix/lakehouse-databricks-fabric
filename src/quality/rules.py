"""Pick data quality rules and build the quarantine condition.

The rules themselves are rows in the table <catalog>.silver.dq_rules
(sql/quality/<domain>_rules.sql, ADR 0013). This module is plain Python with no Spark,
so it is unit tested locally with pytest.
"""

ACTIONS = ["warn", "quarantine", "drop", "fail"]


def get_rules(rules: list[dict], table_name: str, action: str) -> dict[str, str]:
    """{name: constraint} for one table and one action: the format expect_all takes.

    [DATABRICKS BEST PRACTICE] Databricks' get_rules(tag) from "portable and reusable
    expectations". We select on table and action, because one table has rules with
    different actions.
    """
    # input: a list of dicts from silver.dq_rules
    # filter: keep only the rules where table_name = the given table AND action = the given action. 
    # output: a dict with key = rule name and value = constraint.
    # Example: get_rules(rules, "transaction", "quarantine") returns {"transaction_amount_positive": "amount > 0",
    #   "transaction_type_known": "transaction_type IN (...)", ...}
    return {
        rule["name"]: rule["constraint"]
        for rule in rules
        if rule["table_name"] == table_name and rule["action"] == action
    }


def quarantine_sql(rules: dict[str, str]) -> str:
    """SQL expression that is true when a row breaks at least one of the rules.

    [DATABRICKS BEST PRACTICE] Databricks' quarantine pattern: NOT(rule1 AND rule2 ...).
    Using coalesce(..., false): a rule that gives NULL (amount > 0 when amount is NULL)
    counts as broken. Without it NOT(NULL) is NULL, and the row would be in neither dataset.
    """
    if not rules:
        return "false"
    all_rules = " AND ".join(f"({constraint})" for constraint in rules.values())
    return f"NOT coalesce(({all_rules}), false)"