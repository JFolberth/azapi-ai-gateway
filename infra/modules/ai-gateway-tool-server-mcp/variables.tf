variable "name" {
  type     = string
  nullable = false
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.name))
    error_message = "Use 3-63 lowercase letters, digits or hyphens, beginning and ending with a letter or digit."
  }
}

variable "workspace_id" {
  type     = string
  nullable = false
}

variable "display_name" {
  type     = string
  nullable = false
}

variable "description" {
  type        = string
  description = "Optional non-sensitive summary of the tool server; null omits it."
  default     = null
}

variable "endpoints" {
  type = list(object({
    id                = string
    namespace         = string
    kind              = optional(string, "mcp")
    url               = optional(string)
    openapi_spec_path = optional(string)
  }))
  nullable = false
  validation {
    condition = alltrue([for endpoint in var.endpoints :
      endpoint.kind == "mcp" ? try(
        can(regex("^https://[^/@:?#]+(?::443)?(?:/[^?#]*)?$", endpoint.url)) &&
        endpoint.openapi_spec_path == null, false
        ) : endpoint.kind == "openApi" ? try(
        endpoint.url == null && length(trimspace(endpoint.openapi_spec_path)) > 0, false
      ) : false
    ])
    error_message = "Each endpoint must have either kind mcp and a credential-free HTTPS url, or kind openApi and an openapi_spec_path relative to the Terraform root."
  }
}

variable "allow_list" {
  type     = list(string)
  nullable = false
}

variable "block_list" {
  type     = list(string)
  nullable = false
}
