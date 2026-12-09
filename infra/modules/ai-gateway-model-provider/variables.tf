variable "account_id" {
  type        = string
  description = "Explicit Foundry account ARM ID; upstream authorization is owned separately by the Foundry root."
  default     = null
  validation {
    condition = var.provider_type == "Foundry" ? can(regex(
      "(?i)^/subscriptions/[0-9a-f-]{36}/resourceGroups/[^/]+/providers/Microsoft\\.CognitiveServices/accounts/[^/]+$", var.account_id
    )) : var.account_id == null
    error_message = "Foundry requires a Cognitive Services account ARM ID; Custom and GitHub must omit account_id."
  }
}

variable "endpoint" {
  type        = string
  description = "Verified HTTPS provider base URL; Foundry requires an account origin, Custom may include a base path, GitHub must omit it. No credentials, query strings or fragments."
  default     = null
  sensitive   = true
  validation {
    condition = var.provider_type == "GitHub" ? nonsensitive(var.endpoint == null) : nonsensitive(can(regex(
      var.provider_type == "Foundry" ? "^https://[a-zA-Z0-9.-]+/?$" : "^https://[a-zA-Z0-9.-]+(:[0-9]{1,5})?(/[a-zA-Z0-9._~!$&'()*+,;=:@%/-]*)?$", var.endpoint
    )))
    error_message = "Supply a verified HTTPS origin for Foundry, or HTTPS base URL for Custom, without userinfo, query strings or fragments; GitHub must omit endpoint."
  }
}

variable "provider_type" {
  type        = string
  description = "Immutable provider kind. Changing an existing provider's kind is not supported by the service."
  default     = "Foundry"
  nullable    = false
  validation {
    condition     = contains(["Foundry", "Custom", "GitHub"], var.provider_type)
    error_message = "provider_type must be Foundry, Custom or GitHub."
  }
}

variable "custom_headers" {
  type        = map(string)
  description = "Custom-only secret authentication headers. Supply {} explicitly for an unauthenticated backend; omit for Foundry/GitHub. Values are sensitive but persist in Terraform state/plans."
  default     = null
  sensitive   = true
  validation {
    condition     = var.provider_type == "Custom" ? var.custom_headers != null : var.custom_headers == null
    error_message = "Custom requires explicit custom_headers ({} for no authentication); Foundry and GitHub must omit custom_headers."
  }
  validation {
    condition = var.custom_headers == null ? true : alltrue([
      for name, value in var.custom_headers :
      can(regex("^[!#$%&'*+.^_`|~0-9A-Za-z-]+$", name)) && (value == null ? false : length(trimspace(value)) > 0 && !can(regex("[\\r\\n]", value)))
    ])
    error_message = "Custom header names must be HTTP tokens and values must be nonempty single-line strings."
  }
}

variable "github_app" {
  description = "GitHub-only App authentication. Supply all fields privately; private keys remain in Terraform state/plans despite redaction."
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
  validation {
    condition = var.github_app == null ? true : alltrue([
      for value in [var.github_app.app_id, var.github_app.installation_id, var.github_app.private_key] :
      value == null ? false : length(trimspace(value)) > 0
    ])
    error_message = "GitHub App app_id, installation_id and private_key must all be nonempty."
  }
}

variable "name" {
  type        = string
  description = "Gateway provider resource/display name."
  nullable    = false
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.name))
    error_message = "Provider names must be 3–63 lowercase alphanumeric or hyphen characters with alphanumeric ends."
  }
}

variable "workspace_id" {
  type        = string
  description = "Existing service-created gateway default workspace ARM ID; this module does not take ownership of it."
  nullable    = false
}
