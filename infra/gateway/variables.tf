variable "alias_name" {
  type = string
}

variable "backend" {
  description = "Model deployment metadata remains Foundry-specific. Account and endpoint are used only for a Foundry provider."
  type = object({
    account_id    = optional(string)
    endpoint      = optional(string)
    deployment_id = string
    model_version = string
  })
  nullable = false
  validation {
    condition = var.provider_type == "Foundry" ? (
      var.backend.account_id != null && var.backend.endpoint != null
    ) : var.backend.account_id == null && var.backend.endpoint == null
    error_message = "Foundry requires backend.account_id and backend.endpoint; Custom and GitHub must omit both and use their provider-specific authentication."
  }
}

variable "provider_type" {
  type        = string
  description = "Foundry (default), Custom or GitHub model provider. The service does not allow changing an existing provider's kind."
  default     = "Foundry"
  nullable    = false
  validation {
    condition     = contains(["Foundry", "Custom", "GitHub"], var.provider_type)
    error_message = "provider_type must be Foundry, Custom or GitHub."
  }
}

variable "provider_name" {
  type        = string
  description = "Provider resource name; defaults to the existing Foundry identity. Use a distinct reviewed name/state for a new provider kind, not an in-place kind switch."
  default     = "foundry-provider"
  nullable    = false
}

variable "custom_provider" {
  description = "Custom-only verified endpoint and explicit authentication headers ({} means no authentication). Supply secret values privately; Terraform state/plans retain them."
  type = object({
    endpoint = string
    headers  = map(string)
  })
  default   = null
  sensitive = true
  validation {
    condition     = var.provider_type == "Custom" ? var.custom_provider != null : var.custom_provider == null
    error_message = "Custom requires custom_provider; Foundry and GitHub must omit custom_provider."
  }
}

variable "github_app" {
  description = "GitHub-only App authentication; no provider endpoint is supplied. Pass all credentials privately; Terraform state/plans retain the private key."
  type = object({
    app_id          = string
    installation_id = string
    private_key     = string
  })
  default   = null
  sensitive = true
  validation {
    condition     = var.provider_type == "GitHub" ? var.github_app != null : var.github_app == null
    error_message = "GitHub requires github_app; Foundry and Custom must omit github_app."
  }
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
