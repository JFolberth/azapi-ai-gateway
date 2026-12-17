variable "acr_login_server" {
  type = string
}

variable "agent_name" {
  type = string
}

variable "application_insights_id" {
  description = "Optional Foundry telemetry destination; omit to skip runtime ingestion grant."
  type        = string
  default     = null
}

variable "existing_agent" {
  type    = bool
  default = false
}

variable "gateway_alias" {
  type = object({
    id   = string
    name = string
  })
}

variable "gateway_base_url" {
  type = string
}

variable "gateway_tool_server" {
  description = "Explicit tool-server ARM ID and service-returned MCP invocation URL."
  type = object({
    id       = string
    endpoint = string
  })
  sensitive = true
  nullable  = false
  validation {
    condition     = can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft\\.ApiManagement/aigateways/[^/]+/workspaces/default/toolServers/[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.gateway_tool_server.id))
    error_message = "Supply the full gateway tool-server ARM ID."
  }
  validation {
    condition = try(
      lower(regex("^https://([^/:?#]+)", var.gateway_tool_server.endpoint)[0]) == lower(regex("^https://([^/:?#]+)", var.gateway_base_url)[0]) &&
      endswith(var.gateway_tool_server.endpoint, "/default/toolservers/${split("/", var.gateway_tool_server.id)[12]}/mcp"),
      false
    )
    error_message = "The MCP URL must share the model gateway hostname and match the tool-server ID."
  }
}

variable "image_digest" {
  type = string
}

variable "image_repository" {
  type = string
}

variable "project_endpoint" {
  type = string
}

variable "rai_policy_id" {
  description = "Full ARM ID of an existing, reviewed account guardrail; verify it exists before publishing the agent."
  type        = string
  nullable    = false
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
