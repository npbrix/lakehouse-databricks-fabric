# Legend:
# DB-BestPractice   : what Databricks recommends and best in most scenarios
# DB                : a Databricks feature not a Terraform feature
# Terraform-Pattern : a general Terraform pattern, and same with any provider
# Custom            : our own design decision


locals {
  # DB-BestPractice   : one catalog per domain and environment (isolation + ownership).
  # Custom            : our own design decision
  catalog = "${var.env}_${var.domain}"
  # Custom            : bronze is not here because its organized via schema per source system.
  # Custom            : business meaning is organized via domains.
  business_layers = ["silver", "gold"]
}

# --- Catalog -----------------------------------------------------------------
# DB                    : databricks_catalog is a resource from the databricks provider.
# Terraform-Pattern     : "this" is the usual name when a module has only one resource of a type.
# No force_destroy: Terraform refuses to delete a catalog that still holds data.
resource "databricks_catalog" "this" {
  name    = local.catalog
  comment = var.description
  owner   = var.owner # DB-BestPrice: a group owns the catalog, not a person.

  lifecycle {
    # Databricks pattern: Without storage_root, Unity Catalog places the catalog in the metastore's
    # default storage and reports that path back. storage_root "forces replacement", so
    # without this line every plan would want to delete and recreate the catalog.
    ignore_changes = [storage_root, properties]
  }
}


# --- Bronze: one schema + landing volume per source system --------------------
resource "databricks_schema" "bronze" {
  for_each = var.source_systems # Terraform-Pattern: one resource per key, e.g. bronze["core_banking"]

  catalog_name = databricks_catalog.this.name
  name         = "bronze_${each.key}"
  comment      = each.value

  lifecycle { ignore_changes = [properties] }
}

# DB-BestPractice: raw files live in a Unity Catalog volume, governed like tables.
resource "databricks_volume" "landing" {
  for_each = var.source_systems

  catalog_name = databricks_catalog.this.name
  schema_name  = databricks_schema.bronze[each.key].name
  name         = "landing"
  volume_type  = "MANAGED" # storage managed by Unity Catalog (no own storage in Free Edition)
  comment      = "Raw files from ${each.key}"
}

# --- Silver and gold: organised by business meaning ---------------------------
resource "databricks_schema" "business" {
  for_each = toset(local.business_layers)

  catalog_name = databricks_catalog.this.name
  name         = each.key
  comment      = "${each.key} layer for ${var.domain}"
}

# --- Data quality: the domain's rule table--------------------------------------
# Custom: one schema per domain for the rule table dq.rules.
# The rules cover bronze, silver, gold.
# So this rules table does not belong to a specifik layer.
resource "databricks_schema" "quality" {
  catalog_name = databricks_catalog.this.name
  name         = "dq"
  comment      = "Data quality rules for the whole ${var.domain} domain"

  lifecycle {
    ignore_changes = [properties]
  }

}

# --- Tags ----------------------------------------------------------------------
# DB-BestPractice: tag objects so they can be searched, governed and cost allocated.
# Domain and environment are tagged on the catalog. 
# Schemas get the layer and, for bronze, the source system. Tags are not inherited in Unity Catalog.
# Custom: the tag keys domain, env, layer and source_system, and where they are set:
#  domain and env on the catalog, layer (and source_system) on schemas.
resource "databricks_entity_tag_assignment" "catalog" {
  for_each = { domain = var.domain, env = var.env }

  entity_type = "catalogs"
  entity_name = databricks_catalog.this.name
  tag_key     = each.key
  tag_value   = each.value
}

resource "databricks_entity_tag_assignment" "bronze_layer" {
  for_each = var.source_systems

  entity_type = "schemas"
  entity_name = databricks_schema.bronze[each.key].id # id = "catalog.schema"
  tag_key     = "layer"
  tag_value   = "bronze"
}

resource "databricks_entity_tag_assignment" "bronze_source_system" {
  for_each = var.source_systems

  entity_type = "schemas"
  entity_name = databricks_schema.bronze[each.key].id
  tag_key     = "source_system"
  tag_value   = each.key
}

resource "databricks_entity_tag_assignment" "business_layer" {
  for_each = toset(local.business_layers)

  entity_type = "schemas"
  entity_name = databricks_schema.business[each.key].id
  tag_key     = "layer"
  tag_value   = each.key
}

# --- Grants --------------------------------------------------------------------
# databricks_grants is AUTHORITATIVE: it owns ALL grants on the object and removes
# grants made outside Terraform (drift). databricks_grant (singular) only adds one.
# Interview topic: "How do you stop people granting access by hand in the UI?"

# Catalog grants. Privileges on a catalog are inherited by all its schemas.
resource "databricks_grants" "catalog" {
  catalog = databricks_catalog.this.name

  # The pipelines' service principal (run_as) may read and write the whole catalog.
  # Least privilege: no ALL PRIVILEGES, no MANAGE, no CREATE SCHEMA (Terraform owns schemas).
  grant {
    principal = var.writer_principal
    privileges = [
      "USE_CATALOG", "USE_SCHEMA", "SELECT", "MODIFY",
      "CREATE_TABLE", "CREATE_MATERIALIZED_VIEW", "READ_VOLUME",
    ]
  }

  # DB-Pattern: reading a table needs USE CATALOG + USE SCHEMA + SELECT.
  # Readers from other domains get USE CATALOG here (SELECT is given per layer below).
  # Terraform-pattern: A dynamic block writes one grant { } block per principal.
  dynamic "grant" {
    for_each = toset([for g in var.grants : g.principal])
    content {
      principal  = grant.value
      privileges = ["USE_CATALOG"]
    }
  }
}

# Custom: cross-domain reads are granted per layer (here only market gold, from the YAML).
resource "databricks_grants" "layer" {
  for_each = toset([for g in var.grants : g.layer])
  schema   = databricks_schema.business[each.key].id

  dynamic "grant" {
    for_each = [for g in var.grants : g if g.layer == each.key]
    content {
      principal  = grant.value.principal
      privileges = ["USE_SCHEMA", "SELECT"]
    }
  }
}