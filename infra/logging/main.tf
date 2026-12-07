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

module "gateway_application_insights" {
  count             = var.gateway_telemetry == null ? 0 : 1
  source            = "../modules/application-insights"
  location          = var.location
  name              = var.gateway_telemetry.application_insights_name
  resource_group_id = module.resource_group.id
  workspace_id      = module.workspace.id
  native_otlp = {
    monitor_workspace_id = module.monitor_workspace.id
  }
}
