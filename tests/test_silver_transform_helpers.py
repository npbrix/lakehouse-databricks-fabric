import pytest

pytest.importorskip("pyspark")  # Databricks Connect brings pyspark

from transformations.silver_transform_helpers import standardize_customer, standardize_transaction


def test_transaction_codes_are_cleaned(spark) -> None:
    df = spark.createDataFrame(
        [(" t001-00001 ", " Buy ", "sec001")],
        "transaction_id STRING, transaction_type STRING, security_id STRING",
    )
    row = standardize_transaction(df).first()
    assert row.transaction_id == "T001-00001"
    assert row.transaction_type == "buy"
    assert row.security_id == "SEC001"


def test_a_missing_security_stays_missing(spark) -> None:
    # A deposit has no security. Cleaning must not turn NULL into a value.
    df = spark.createDataFrame(
        [("T001-00002", "deposit", None)],
        "transaction_id STRING, transaction_type STRING, security_id STRING",
    )
    assert standardize_transaction(df).first().security_id is None


def test_customer_email_is_lower_case(spark) -> None:
    df = spark.createDataFrame(
        [(" Customer 1 ", " Customer1@Example.com", "Aarhus ", "LOW")],
        "name STRING, email STRING, city STRING, risk_profile STRING",
    )
    row = standardize_customer(df).first()
    assert (row.name, row.email, row.city, row.risk_profile) == (
        "Customer 1",
        "customer1@example.com",
        "Aarhus",
        "low",
    )