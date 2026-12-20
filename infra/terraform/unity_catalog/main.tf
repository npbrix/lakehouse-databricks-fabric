# TO DO: This file must be re-visited

locals {
  # One source of truth
  uc_config = yamldecode(file("${path.module}/../../../config/unity_catalog.yml"))
  grants    = lookup(local.uc_config, "grants", [])
}

# Safety net: the tfvars file must match the selected Terraform workspace,
# so dev settings can never be applied to the prod state by mistake.
resource "terraform_data" "env_guard" {
  lifecycle {
    precondition {
      condition     = var.env == terraform.workspace
      error_message = "env (${var.env}) must match the Terraform workspace (${terraform.workspace})."
    }
  }
}

# Service principals: machine identities, one set per environment.
# Pipelines and jobs in test and prod run as sp_pipelines.
resource "databricks_service_principal" "cicd" {
  display_name = "sp_cicd_${var.env}"
}

# one per domain, so the wealth pipelines can never write to the market catalog.
resource "databricks_service_principal" "pipelines" {
  for_each     = local.uc_config.domains
  display_name = "sp_pipelines_${each.key}_${var.env}" #e.g. sp_pipelines_wealth_dev
}

# CI/CD deploys bundles and runs Terraform, so in Free Edition it is a workspace admin.
# In production it would own the catalogs it manages instead of the whole workspace.
data "databricks_group" "admins" {
  display_name = "admins"
}

resource "databricks_group_member" "cicd_admin" {
  group_id  = data.databricks_group.admins.id
  member_id = databricks_service_principal.cicd.id
}

module "domain" {
  source   = "./modules/domain"
  for_each = local.uc_config.domains # module.domain["wealth"], module.domain["market"]

  env            = var.env
  domain         = each.key
  description    = each.value.description
  source_systems = each.value.source_systems
  owner          = lookup(each.value, "owner", null)

  # UC grants to a service principal use its application ID, not its display name.
  writer_principal = databricks_service_principal.pipelines[each.key].application_id

  # Only the grants that belong to this domain.
  grants = [
    for g in local.grants : { principal = g.principal, layer = g.layer }
    if g.domain == each.key
  ]
}