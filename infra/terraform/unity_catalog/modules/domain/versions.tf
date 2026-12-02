# Every module must say which provider it uses. Without this block Terraform
# guesses "hashicorp/databricks", which does not exist, and terraform init fails.
# The version is set only in the root (versions.tf); the module just names the source.

terraform {
  required_providers {
    databricks = {
      source = "databricks/databricks"
    }
  }
}