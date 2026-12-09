module "resource_group" {
  source          = "../modules/resource-group"
  subscription_id = var.subscription_id
  location        = var.location
  name            = var.resource_group_name
}

module "gateway" {
  source            = "../modules/ai-gateway"
  name              = var.gateway_name
  location          = var.location
  resource_group_id = module.resource_group.id
  sku               = var.gateway_sku
}

locals {
  workspace_id = "${module.gateway.id}/workspaces/default"
}

module "provider" {
  source         = "../modules/ai-gateway-model-provider"
  name           = var.provider_name
  provider_type  = var.provider_type
  workspace_id   = local.workspace_id
  account_id     = var.backend.account_id
  endpoint       = var.provider_type == "Custom" ? try(var.custom_provider.endpoint, null) : var.backend.endpoint
  custom_headers = var.custom_provider == null ? null : var.custom_provider.headers
}

module "model" {
  source        = "../modules/ai-gateway-model"
  name          = var.model_name
  provider_id   = module.provider.id
  deployment_id = var.backend.deployment_id
  model_version = var.backend.model_version
}

module "alias" {
  source               = "../modules/ai-gateway-model-alias"
  name                 = var.alias_name
  workspace_id         = local.workspace_id
  model_id             = length(var.alias_backend_models) == 0 ? module.model.id : null
  backend_models       = var.alias_backend_models
  auto_model_selection = var.auto_model_selection
}

module "telemetry_publisher" {
  count              = nonsensitive(var.telemetry == null) ? 0 : 1
  source             = "../modules/role-assignment"
  principal_id       = module.gateway.principal_id
  role_definition_id = "/subscriptions/${split("/", nonsensitive(var.telemetry.data_collection_rule_id))[2]}/providers/Microsoft.Authorization/roleDefinitions/3913510d-42f4-4e42-8a64-420c390055eb"
  scope_id           = nonsensitive(var.telemetry.data_collection_rule_id)
}

module "telemetry_exporter" {
  count           = nonsensitive(var.telemetry == null) ? 0 : 1
  source          = "../modules/ai-gateway-telemetry-exporter"
  name            = "otlp"
  workspace_id    = local.workspace_id
  endpoints       = var.telemetry.endpoints
  payload_capture = false
  depends_on      = [module.telemetry_publisher]
}
