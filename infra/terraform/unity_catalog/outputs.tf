# Output values for the entire Unity Catalog setup except for the domain modules, which have their own outputs.tf file.
# Outputs are printed in the terminal after Terraform apply,
# and can be read any time with: "terraform output"

# module.domain is a map with one entry per domain (for each),
# for = collect the "catalog" output from each module instance into one list.
output "catalogs" {
  value = [for d in module.domain : d.catalog]
}

# Used in databricks.yml - one per domain.
# Databricks-pattern: a service principal is identified by its application ID (UUID).
# Pipelines and jobs in test and prod run as this:
# databricks.yml use it in run_as.
output "pipelines_service_principal" {
  value = { for domain, sp in databricks_service_principal.pipelines : domain => sp.application_id }
}

# Application ID (UUID) of the CI/CD service principal.
# The deploy pipeline (e.g. GitHub Actions) authenticates as this identity
# to run "databricks bundle deploy" against test and prod.
output "cicd_service_principal" {
  value = databricks_service_principal.cicd.application_id
}

# To DO: OAuth secret must still be created via the GitHub UI service:
# principals\secrets and save it directly in the GitHub secrets.