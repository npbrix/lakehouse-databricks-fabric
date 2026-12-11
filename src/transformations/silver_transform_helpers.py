"""HELPER MODULE, not run on its own. 
Imported by: src/pipelines/silver_wealth.py, src/pipelines/silver_market.py,
 tests/test_silver_transform_helpers.py.

Standardize bronze rows for silver: one function per silver table, DataFrame in, DataFrame out.

The column types already come from the bronze contract (explicit schema, ADR 0002). A value that
does not fit its type is not silently turned into NULL: Auto Loader keeps it in _rescued_data,
and the silver rule *_no_rescued_data sends the row to quarantine. 

This step cleans values:
trimmed text and one spelling per code, so the rules and the joins compare like with like.

"""

import logging

from pyspark.sql import Column, DataFrame
from pyspark.sql import functions as f

logger = logging.getLogger(__name__)

def clean_code(column:str) -> Column:
    """Codes like ' Buy' and 'buy' mean the same: trim and lower case."""
    return f.lower(f.trim(f.col(column)))

def clean_id(column: str) -> Column:
    """Text keys and ISO codes like ' sec001' and 'SEC001': trim and upper case."""
    return f.upper(f.trim(f.col(column)))

def standardize_customer(df: DataFrame) -> DataFrame:
    logger.info("Standardizing bronze customers for silver.customer")
    return df.withColumns({
        "name": f.trim("name"),
        "email": clean_code("email"),
        "city": f.trim("city"),
        "risk_profile": clean_code("risk_profile"),
    })

def standardize_account(df: DataFrame) -> DataFrame:
    logger.info("Standardizing bronze accounts for silver.account")
    return df.withColumns({
            "account_type": clean_code("account_type")
    })


def standardize_transaction(df: DataFrame) -> DataFrame:
    logger.info("Standardizing bronze transactions for silver.transaction")
    return df.withColumns({
            "transaction_id": clean_id("transaction_id"),
            "transaction_type": clean_code("transaction_type"),
            "security_id": clean_id("security_id"),
    })


def standardize_security(df: DataFrame) -> DataFrame:
    logger.info("Standardizing bronze securities for silver.security")
    return df.withColumns({
            "security_id": clean_id("security_id"),
            "isin": clean_id("isin"),
            "name": f.trim("name"),
            "instrument_type": clean_id("instrument_type"),
            "parent_security_id": clean_id("parent_security_id"),
            "currency": clean_id("currency"),
    })


def standardize_price(df: DataFrame) -> DataFrame:
    logger.info("Standardizing bronze prices for silver.price")
    return df.withColumns({
            "security_id": clean_id("security_id"),
            "currency": clean_id("currency"),
    })

