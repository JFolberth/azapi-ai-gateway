variable "acr_login_server" {
  type        = string
  description = "Reviewed existing ACR login hostname, without scheme or path."
  nullable    = false
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]*\\.azurecr\\.io$", var.acr_login_server))
    error_message = "Supply the existing public Azure ACR login hostname only."
  }
}
variable "agent_name" {
  type        = string
  description = "Logical agent name including the environment; changing it requires replacing a protected resource."
  nullable    = false
  validation {
    condition     = can(regex("^[a-zA-Z0-9][a-zA-Z0-9_-]{0,62}$", var.agent_name))
    error_message = "Use 1-63 alphanumeric, underscore or hyphen characters with an alphanumeric start."
  }
}
variable "container_image_digest" {
  type        = string
  description = "Existing linux/amd64 image digest including sha256:, supplied by the separate image publication process."
  nullable    = false
  validation {
    condition     = can(regex("^sha256:[0-9a-f]{64}$", var.container_image_digest))
    error_message = "Use sha256: followed by exactly 64 lowercase hexadecimal characters; tags are not accepted."
  }
}
variable "container_image_repository" {
  type        = string
  description = "Existing ACR repository path without registry, tag or digest; match registry pull authorization."
  nullable    = false
  validation {
    condition     = length(var.container_image_repository) <= 255 && can(regex("^[a-z0-9]+([._-][a-z0-9]+)*(/[a-z0-9]+([._-][a-z0-9]+)*)*$", var.container_image_repository))
    error_message = "Use a lowercase repository path without a registry, tag, digest or condition-expression characters."
  }
}
variable "cpu" {
  type        = string
  description = "Per-session vCPU. Must pair with memory as 0.5/1Gi, 1/2Gi or 2/4Gi."
  default     = "0.5"
  nullable    = false
  validation {
    condition     = contains(["0.5", "1", "2"], var.cpu)
    error_message = "Supported vCPU values are 0.5, 1 and 2."
  }
}

variable "existing_agent" {
  type        = bool
  description = "Read and verify the existing logical agent's instance identity during a version update. Leave false when creating an agent."
  default     = false
  nullable    = false
}

variable "gateway_base_url" {
  type        = string
  description = "Reviewed full HTTPS gateway model API base URL including the environment-specific route; never derived from region."
  nullable    = false
  validation {
    condition     = can(regex("^https://[a-zA-Z0-9.-]+(/[^[:space:]?#@]*)?/models/openai/v1/?$", var.gateway_base_url))
    error_message = "Supply the reviewed HTTPS model API base URL ending in /models/openai/v1 with an optional trailing slash, without credentials, whitespace, query or fragment."
  }
}

variable "gateway_model_alias" {
  type        = string
  description = "Existing gateway model alias; the caller owns authorization for the platform-created runtime agent principal."
  nullable    = false
  validation {
    condition     = can(regex("^[a-zA-Z0-9][a-zA-Z0-9._-]*$", var.gateway_model_alias))
    error_message = "Use the existing nonempty gateway alias name, not a URL."
  }
}

variable "gateway_mcp_url" {
  type        = string
  description = "Complete service-returned HTTPS gateway MCP URL, on the same origin as the model endpoint."
  sensitive   = true
  nullable    = false
  validation {
    condition     = can(regex("^https://[a-zA-Z0-9.-]+(:443)?/default/toolservers/[a-z0-9][a-z0-9-]{1,61}[a-z0-9]/mcp$", var.gateway_mcp_url))
    error_message = "Supply the full HTTPS gateway MCP endpoint without query, fragment, credentials or a nonstandard port."
  }
}
variable "idle_timeout_seconds" {
  type        = number
  description = "Session idle timeout in seconds (120-14400); default 900. Longer active sessions increase compute cost."
  default     = 900
  nullable    = false
  validation {
    condition     = floor(var.idle_timeout_seconds) == var.idle_timeout_seconds && var.idle_timeout_seconds >= 120 && var.idle_timeout_seconds <= 14400
    error_message = "Use an integer idle timeout from 120 through 14400 seconds."
  }
}
variable "memory" {
  type        = string
  description = "Per-session memory, paired with cpu. Supported pairs: 0.5/1Gi, 1/2Gi and 2/4Gi."
  default     = "1Gi"
  nullable    = false
  validation {
    condition     = contains(["1Gi", "2Gi", "4Gi"], var.memory)
    error_message = "Supported memory values are 1Gi, 2Gi and 4Gi."
  }
}
variable "project_endpoint" {
  type        = string
  description = "Reviewed existing Foundry HTTPS project data-plane endpoint, not its ARM ID."
  nullable    = false
  validation {
    condition     = can(regex("^https://[a-zA-Z0-9.-]+/api/projects/[a-zA-Z0-9_-]+/?$", var.project_endpoint))
    error_message = "Use the existing HTTPS project endpoint ending in /api/projects/<project>, without a query."
  }
}
variable "rai_policy_id" {
  type        = string
  description = "Full ARM ID of an existing reviewed account policy. Verify policy existence and live filtering separately."
  nullable    = false
  validation {
    condition     = can(regex("(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft\\.CognitiveServices/accounts/[^/]+/raiPolicies/[^/]+$", var.rai_policy_id))
    error_message = "Supply the full ARM ID of an existing account-scoped RAI policy."
  }
}