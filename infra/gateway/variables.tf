variable "alias_name" {
  type = string
}

variable "backend" {
  type = object({
    account_id    = string
    endpoint      = string
    deployment_id = string
    model_version = string
  })
}

variable "gateway_name" {
  type = string
}

variable "gateway_sku" {
  type = object({
    name     = string
    tier     = optional(string)
    capacity = optional(number)
  })
  default = null
}

variable "location" {
  type = string
}

variable "model_name" {
  type = string
}

variable "policy_limits" {
  type = object({
    requests_per_minute = number
    tokens_per_minute   = number
    monthly_cost_usd    = number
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

variable "telemetry" {
  description = "Opt-in, service-returned native OTLP endpoints and ingestion DCR."
  type = object({
    data_collection_rule_id = string
    endpoints = object({
      logs    = string
      metrics = string
      traces  = string
    })
  })
  default   = null
  sensitive = true
}

variable "tenant_id" {
  type        = string
  description = "Workload tenant ID, independent of the state backend."
  nullable    = false
}
