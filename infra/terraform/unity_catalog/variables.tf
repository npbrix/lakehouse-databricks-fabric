variable "env" {
  description = "Environment: dev, test or prod. Becomes the catalog prefix, e.g. dev_wealth."
  type        = string

  validation {
    condition     = contains(["dev", "test", "prod"], var.env)
    error_message = "env must be dev, test or prod."
  }
}

variable "databricks_host" {
  description = "Workspace URL for this environment. The same for all three in Free Edition - one per environment in the paid plan."
  type        = string
}

# Declared here and used in providers.tf file.
variable "databricks_profile" {
  description = "Profile in /npbri/.databrickscfg. Leave null: locally the provider reads DATABRICKS_CONFIG_PROFILE, in CI the service principal's environment variables."
  type        = string
  default     = null
}