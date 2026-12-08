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
