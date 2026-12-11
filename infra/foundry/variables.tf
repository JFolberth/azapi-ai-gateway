variable "account_name" {
  type = string
}

variable "application_insights_name" {
  type = string
}

variable "deployment_principal" {
  description = "Explicitly approved deployer object identity for project-scoped Foundry data-plane access; Azure Owner alone is insufficient."
  type = object({
    id   = string
    type = string
  })
  default = null
}

variable "gateway_principal_id" {
  description = "Set after creating the gateway, then reapply this root."
  type        = string
  default     = null
}

variable "location" {
  type = string
}

variable "model" {
  description = "deployment_name names the Azure deployment resource; name selects its provider-side model. These may differ."
  type = object({
    deployment_name = string
    name            = string
    version         = string
    capacity        = number
  })
}

variable "project_name" {
  type = string
}

variable "project_telemetry_enabled" {
  description = "Opt in to the Foundry project telemetry connection."
  type        = bool
  default     = false
}

variable "registry" {
  type = object({
    id           = string
    login_server = string
  })
}

variable "resource_group_name" {
  type = string
}

variable "subscription_id" {
  type        = string
  description = "Workload subscription ID, independent of the state backend."
  nullable    = false
}

variable "tags" {
  type        = map(string)
  description = "Non-sensitive tags."
  default     = {}
}

variable "telemetry_metadata_version" {
  description = "Increment when rotating the project connection metadata."
  type        = number
  default     = 1
}

variable "tenant_id" {
  type        = string
  description = "Workload tenant ID, independent of the state backend."
  nullable    = false
}

variable "workspace_id" {
  type = string
}
