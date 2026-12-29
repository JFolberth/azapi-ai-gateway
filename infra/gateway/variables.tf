variable "alias_name" {
  type = string
}

variable "alias_backend_models" {
  description = "Optional complete set of existing registered gateway models for the alias. Empty uses the model created by this root; otherwise include that model explicitly if desired."
  type = list(object({
    resource_id         = string
    selector_model_name = optional(string)
    priority            = optional(number, 0)
    weight              = optional(number, 100)
  }))
  default  = []
  nullable = false
}

variable "auto_model_selection" {
  description = "Opt-in Balanced selection across at least two alias_backend_models with canonical selector names. Null retains priority-only routing."
  type = object({
    objective = string
  })
  default = null
}

variable "backend" {
  description = "Foundry-specific deployment metadata: model_name is the provider-side model, independent of deployment_id's final segment and this root's model_name. Account/endpoint are Foundry-only."
  type = object({
    account_id    = optional(string)
    endpoint      = optional(string)
    deployment_id = string
    model_name    = string
    model_version = string
  })
  nullable = false
  validation {
    condition = var.provider_type == "Foundry" ? (
      var.backend.account_id != null && var.backend.endpoint != null
    ) : var.backend.account_id == null && var.backend.endpoint == null
    error_message = "Foundry requires backend.account_id and backend.endpoint; Custom must omit both and use custom_provider."
  }
}

variable "provider_type" {
  type        = string
  description = "Foundry (default) or Custom model provider. The service does not allow changing an existing provider's kind."
  default     = "Foundry"
  nullable    = false
  validation {
    condition     = contains(["Foundry", "Custom"], var.provider_type)
    error_message = "provider_type must be Foundry or Custom."
  }
}

variable "provider_name" {
  type        = string
  description = "Provider resource name; defaults to the existing Foundry identity. Use a distinct reviewed name/state for a new Custom provider, not an in-place kind switch."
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
    error_message = "Custom requires custom_provider; Foundry must omit custom_provider."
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

variable "tool_servers" {
  description = "MCP tool servers keyed by resource name. MCP URLs, OpenAPI files and tool policies are Terraform-owned; do not put credentials in them."
  type = map(object({
    display_name = string
    description  = optional(string)
    endpoints = list(object({
      id                = string
      namespace         = string
      kind              = optional(string, "mcp")
      url               = optional(string)
      openapi_spec_path = optional(string)
    }))
    allow_list = list(string)
    block_list = list(string)
  }))
  default  = {}
  nullable = false
  validation {
    condition = alltrue([
      for name, server in var.tool_servers :
      can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", name)) &&
      length(trimspace(server.display_name)) > 0 &&
      length(server.endpoints) > 0 &&
      alltrue([for endpoint in server.endpoints :
        length(trimspace(endpoint.id)) > 0 &&
        length(trimspace(endpoint.namespace)) > 0 &&
        (endpoint.kind == "mcp" ? try(
          can(regex("^https://[^/@:?#]+(?::443)?(?:/[^?#]*)?$", endpoint.url)) &&
          endpoint.openapi_spec_path == null, false
          ) : endpoint.kind == "openApi" ? try(
          endpoint.url == null && length(trimspace(endpoint.openapi_spec_path)) > 0, false
        ) : false)
      ])
    ])
    error_message = "Use valid server names, nonempty display names, endpoint IDs and namespaces; each endpoint must have either an MCP HTTPS url or an openApi openapi_spec_path relative to the Terraform root."
  }
}

variable "model_name" {
  type        = string
  description = "Gateway backend-model resource/display name; backend.model_name separately identifies the provider-side model."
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
  description = "Opt-in gateway-owned native-OTLP Application Insights linked to shared logging workspaces. Leave exporter_enabled false until Azure returns its DCR/endpoints; then enable with a separately reviewed plan."
  type = object({
    application_insights_name = string
    workspace_id              = string
    monitor_workspace_id      = string
    exporter_enabled          = optional(bool, false)
  })
  default = null
}

variable "tenant_id" {
  type        = string
  description = "Workload tenant ID, independent of the state backend."
  nullable    = false
}
