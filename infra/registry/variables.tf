variable "location" {
  type = string
}

variable "registry_name" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "sku" {
  type    = string
  default = "Basic"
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

variable "workspace_id" {
  type = string
}
