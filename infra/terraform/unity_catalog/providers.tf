# Logs in with the same profile as the Databricks CLI (/.databrickscfg).
# This tell Terraform how to talk to Databricks, which workspace and how to log in.
provider "databricks" {
  host    = var.databricks_host    # which workspsace to talk to. This is the URL of the workspace, which is the same in all three files for the free edition.
  profile = var.databricks_profile # "var." is the Terraform in-built input variable.
}