terraform {
  # 1.7+ gives import blocks (step 7) 
  # and terraform_data (the env guard in main.tf).
  required_version = ">= 1.7"

  required_providers {
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.0" # the exact version is locked in .terraform.lock.hcl
    }
  }
}