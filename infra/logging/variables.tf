variable "gateway_telemetry" {
  description = "Explicit opt-in to a gateway Application Insights component with native OTLP."
  type = object({
    application_insights_name = string
  })
  default = null
}

variable "location" {
  type = string
}

variable "monitor_workspace_name" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "retention_days" {
  type    = number
  default = 30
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

variable "tenant_id" {
  type        = string
  description = "Workload tenant ID, independent of the state backend."
  nullable    = false
}

variable "workspace_name" {
  type = string
}
