terraform {
  required_version = ">= 1.11, < 2.0"
  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.14.0"
    }
  }
  backend "azurerm" {
    use_azuread_auth = true
  }
}

provider "azapi" {
  subscription_id            = var.subscription_id
  tenant_id                  = var.tenant_id
  skip_provider_registration = true
  default_tags               = var.tags
}

variable "subscription_id" {
  type        = string
  description = "Workload subscription ID, independent of the state backend."
  nullable    = false
}

variable "tenant_id" {
  type        = string
  description = "Workload tenant ID, independent of the state backend."
  nullable    = false
}

variable "tags" {
  type        = map(string)
  description = "Non-sensitive tags."
  default     = {}
}
