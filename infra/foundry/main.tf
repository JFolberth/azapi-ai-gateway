variable "location" {
  type = string
}
variable "resource_group_name" {
  type = string
}
variable "account_name" {
  type = string
}
variable "project_name" {
  type = string
}
variable "model" {
  type = object({
    deployment_name = string
    name            = string
    version         = string
    capacity        = number
  })
}
variable "registry" {
  type = object({
    id           = string
    login_server = string
  })
}
variable "workspace_id" {
  type = string
}
variable "application_insights_name" {
  type = string
}
variable "gateway_principal_id" {
  description = "Set after creating the gateway, then reapply this root."
  type        = string
  default     = null
}
variable "project_telemetry_enabled" {
  description = "Opt in to the Foundry project telemetry connection."
  type        = bool
  default     = false
}
variable "telemetry_metadata_version" {
  description = "Increment when rotating the project connection metadata."
  type        = number
  default     = 1
}

module "resource_group" {
  source          = "../modules/resource-group"
  subscription_id = var.subscription_id
  location        = var.location
  name            = var.resource_group_name
}
module "account" {
  source            = "../modules/foundry-account"
  location          = var.location
  name              = var.account_name
  resource_group_id = module.resource_group.id
}
module "project" {
  source     = "../modules/foundry-project"
  account_id = module.account.id
  location   = var.location
  name       = var.project_name
}
module "model" {
  source        = "../modules/model-deployment"
  account_id    = module.account.id
  name          = var.model.deployment_name
  model_name    = var.model.name
  model_version = var.model.version
  capacity      = var.model.capacity
}
module "registry_connection" {
  source                = "../modules/foundry-project-acr-connection"
  name                  = "container-registry"
  project_id            = module.project.id
  project_principal_id  = module.project.principal_id
  registry_id           = var.registry.id
  registry_login_server = var.registry.login_server
}
data "azapi_resource" "registry" {
  type                   = "Microsoft.ContainerRegistry/registries@2026-09-01-preview"
  resource_id            = var.registry.id
  response_export_values = ["properties.roleAssignmentMode"]
  lifecycle {
    postcondition {
      condition     = self.output.properties.roleAssignmentMode == "LegacyRegistryPermissions"
      error_message = "This example grants AcrPull only to a registry using LegacyRegistryPermissions; ABAC registries need separately reviewed repository-scoped permissions."
    }
  }
}
module "registry_pull" {
  source             = "../modules/role-assignment"
  principal_id       = module.project.principal_id
  role_definition_id = "/subscriptions/${split("/", var.registry.id)[2]}/providers/Microsoft.Authorization/roleDefinitions/7f951dda-4ed3-4680-a7ca-43fe172d538d"
  scope_id           = var.registry.id
  depends_on         = [data.azapi_resource.registry]
}
module "gateway_foundry_user" {
  count              = var.gateway_principal_id == null ? 0 : 1
  source             = "../modules/role-assignment"
  principal_id       = var.gateway_principal_id
  role_definition_id = "/subscriptions/${var.subscription_id}/providers/Microsoft.Authorization/roleDefinitions/53ca6127-db72-4b80-b1b0-d745d6d5456d"
  scope_id           = module.account.id
}
module "gateway_inference" {
  count              = var.gateway_principal_id == null ? 0 : 1
  source             = "../modules/role-assignment"
  principal_id       = var.gateway_principal_id
  role_definition_id = "/subscriptions/${var.subscription_id}/providers/Microsoft.Authorization/roleDefinitions/5e0bd9bd-7b93-4f28-af87-19fc36ad61bd"
  scope_id           = module.account.id
}
module "application_insights" {
  source                     = "../modules/application-insights"
  location                   = var.location
  name                       = var.application_insights_name
  resource_group_id          = module.resource_group.id
  workspace_id               = var.workspace_id
  export_connection_metadata = var.project_telemetry_enabled
}
module "project_telemetry_publisher" {
  count              = var.project_telemetry_enabled ? 1 : 0
  source             = "../modules/role-assignment"
  principal_id       = module.project.principal_id
  role_definition_id = "/subscriptions/${var.subscription_id}/providers/Microsoft.Authorization/roleDefinitions/3913510d-42f4-4e42-8a64-420c390055eb"
  scope_id           = module.application_insights.id
}
module "project_telemetry" {
  count                   = var.project_telemetry_enabled ? 1 : 0
  source                  = "../modules/foundry-project-connection"
  name                    = "application-insights"
  project_id              = module.project.id
  application_insights_id = module.application_insights.id
  connection_string       = module.application_insights.connection_string
  metadata_version        = var.telemetry_metadata_version
  depends_on              = [module.project_telemetry_publisher]
}
output "gateway_backend" {
  value = {
    account_id    = module.account.id
    endpoint      = module.account.endpoint
    deployment_id = module.model.id
    model_version = module.model.model_version
  }
}
output "project_id" {
  value = module.project.id
}
output "project_principal_id" {
  value = module.project.principal_id
}
output "application_insights_id" {
  value = module.application_insights.id
}
