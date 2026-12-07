variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "registry_name" {
  type = string
}

variable "sku" {
  type    = string
  default = "Basic"
}

variable "workspace_id" {
  type = string
}

module "resource_group" {
  source          = "../modules/resource-group"
  subscription_id = var.subscription_id
  location        = var.location
  name            = var.resource_group_name
}

module "registry" {
  source            = "../modules/container-registry"
  location          = var.location
  name              = var.registry_name
  resource_group_id = module.resource_group.id
  sku_name          = var.sku
}

module "diagnostics" {
  source                     = "../modules/diagnostic-setting"
  name                       = "registry-diagnostics"
  resource_id                = module.registry.id
  workspace_id               = var.workspace_id
  log_categories             = ["ContainerRegistryLoginEvents", "ContainerRegistryRepositoryEvents"]
  disabled_metric_categories = ["AllMetrics"]
}

output "registry_id" {
  value = module.registry.id
}

output "login_server" {
  value = module.registry.login_server
}
