# Output are the module's return values and the variables.tf file holds the parameters.
# The entire terraform folder uses them as module.domain["wealth"].catalog, and its own outputs.tf shows them
# in the terminal after terraform apply (or later with: terraform output).

output "catalog" {
  value = databricks_catalog.this.name
}

# Every schema the module creates is returned in this list.
# e.g. "dev_wealth.bronze_core_banking", "dev_wealth.silver",...
output "schemas" {
  value = concat(
    [for s in databricks_schema.bronze : s.id],
    [for s in databricks_schema.business : s.id],
    [databricks_schema.quality.id],
  )
}