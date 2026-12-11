from quality.rule_helpers import get_rules, quarantine_sql

RULES = [
    {"name": "transaction_amount_positive", "table_name": "transaction",
     "constraint": "amount > 0", "action": "quarantine"},
    {"name": "transaction_id_not_null", "table_name": "transaction",
     "constraint": "transaction_id IS NOT NULL", "action": "fail"},
    {"name": "customer_id_not_null", "table_name": "customer",
     "constraint": "customer_id IS NOT NULL", "action": "fail"},
]


def test_get_rules_picks_table_and_action() -> None:
    assert get_rules(RULES, "transaction", "fail") == {
        "transaction_id_not_null": "transaction_id IS NOT NULL"
    }


def test_get_rules_without_a_match_is_empty() -> None:
    assert get_rules(RULES, "account", "warn") == {}


def test_quarantine_sql_negates_all_rules() -> None:
    sql = quarantine_sql({"a": "amount > 0", "b": "security_id IS NULL"})
    assert sql == "NOT coalesce(((amount > 0) AND (security_id IS NULL)), false)"


def test_no_quarantine_rules_quarantines_nothing() -> None:
    assert quarantine_sql({}) == "false"