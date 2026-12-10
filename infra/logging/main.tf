module "resource_group" {
  source          = "../modules/resource-group"
  subscription_id = var.subscription_id
  location        = var.location
  name            = var.resource_group_name
}

module "workspace" {
  source            = "../modules/log-analytics"
  location          = var.location
  name              = var.workspace_name
  resource_group_id = module.resource_group.id
  retention_in_days = var.retention_days
  sku_name          = "PerGB2018"
}

module "monitor_workspace" {
  source                  = "../modules/monitor-workspace"
  location                = var.location
  name                    = var.monitor_workspace_name
  resource_group_id       = module.resource_group.id
  resource_context_access = true
}
