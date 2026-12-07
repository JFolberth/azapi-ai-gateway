variable "location" {
  type = string
}
variable "resource_group_name" {
  type = string
}
variable "gateway_name" {
  type = string
}
variable "gateway_sku" {
  type = object({
    name     = string
    tier     = optional(string)
    capacity = optional(number)
  })
  default = null
}
variable "backend" {
  type = object({
    account_id    = string
    endpoint      = string
    deployment_id = string
    model_version = string
  })
}
variable "model_name" {
  type = string
}
variable "alias_name" {
  type = string
}
variable "policy_limits" {
  type = object({
    requests_per_minute = number
    tokens_per_minute   = number
    monthly_cost_usd    = number
  })
}
variable "telemetry" {
  description = "Opt-in, service-returned native OTLP endpoints and ingestion DCR."
  type = object({
    data_collection_rule_id = string
    endpoints = object({
      logs    = string
      metrics = string
      traces  = string
    })
  })
  default   = null
  sensitive = true
}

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
  source       = "../modules/ai-gateway-model-provider"
  name         = "foundry-provider"
  workspace_id = local.workspace_id
  account_id   = var.backend.account_id
  endpoint     = var.backend.endpoint
}
module "model" {
  source        = "../modules/ai-gateway-model"
  name          = var.model_name
  provider_id   = module.provider.id
  deployment_id = var.backend.deployment_id
  model_version = var.backend.model_version
}
module "alias" {
  source        = "../modules/ai-gateway-model-alias"
  name          = var.alias_name
  workspace_id  = local.workspace_id
  model_id      = module.model.id
  policy_limits = var.policy_limits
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
output "gateway_principal_id" {
  value = module.gateway.principal_id
}
output "gateway_hostname" {
  description = "Service-returned hostname; obtain the complete model route from Azure."
  value       = module.gateway.hostname
}
output "alias_id" {
  value = module.alias.id
}
output "alias_name" {
  value = module.alias.name
}
