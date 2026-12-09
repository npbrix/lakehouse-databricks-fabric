"""Shared test setup. pytest reads this file automatically before it runs any test.

Most tests in this repo are plain Python (YAML config, rule helpers) and need nothing.

A few tests check PySpark code (src/transformations/). They need a Spark session, and
this file gives them one, created on Databricks, not on this local machine.
"""

import pytest


# A fixture is something a test asks for by name. A test written as
#     def test_something(spark): ...
# gets the value this function returns as its `spark` argument.
# scope="session" = create it once for the whole test run, not once per test,
# because starting a remote session takes several seconds.
@pytest.fixture(scope="session")
def spark():
    """Return a Spark session that runs on Databricks serverless compute.

    How it works:
    - Databricks Connect (in requirements-dev.txt) sends the DataFrame code from the local machine
      to Databricks and returns the result. Nothing runs on a local Spark.
    - It logs in with the profile named in the environment variable
      DATABRICKS_CONFIG_PROFILE (from ~/.databrickscfg), the same login as the CLI.
    - serverless(True): use serverless compute, so no cluster has to be started.

    If there is no connection (no profile, no network, Databricks Connect not
    installed), the tests that ask for `spark` are skipped, not failed. So pytest still
    runs the plain Python tests anywhere, e.g. in CI without Databricks credentials.
    """
    try:
        from databricks.connect import DatabricksSession

        return DatabricksSession.builder.serverless(True).getOrCreate()
    except (ImportError, RuntimeError) as error:
        pytest.skip(f"No Databricks connection, Spark tests skipped: {error}")

