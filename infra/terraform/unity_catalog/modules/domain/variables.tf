# The module is building everything for for one domain.

variable "env" {
  description = "Environment name: dev, test, prod."
  type        = string
}

variable "domain" {
  description = "Domain name, e.g. wealth."
  type        = string
}

variable "description" {
  description = "What the domain covers. Becomes the catalog comment."
  type        = string
}

# Example: {core_banking = "Core banking system", legacy_accounts = "Legacy account system"}
variable "source_systems" {
  description = "The domain's source system with a short description of each."
  type        = map(string)
}

variable "writer_principal" {
  description = "Application ID of the service principal that the pipelines run as"
  type        = string
}

variable "owner" {
  description = "Group that owns the Data Catalog. Leave empty to keep the creator as the owner."
  type        = string
  default     = null
}

# Example: [{principal = "account users", layer = "gold"}]
variable "grants" {
  description = "Other principals that may read one of the domain's layers"
  type = list(object({
    principal = string,
    layer     = string
  }))
  default = []
}