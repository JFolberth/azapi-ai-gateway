variable "project_endpoint" {
  type = string
}
variable "agent_name" {
  type = string
}
variable "acr_login_server" {
  type = string
}
variable "image_repository" {
  type = string
}
variable "image_digest" {
  type = string
}
variable "gateway_base_url" {
  type = string
}
variable "gateway_alias" {
  type = object({
    id   = string
    name = string
  })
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

module "agent" {
  source                     = "../modules/hosted-agent"
  project_endpoint           = var.project_endpoint
  agent_name                 = var.agent_name
  acr_login_server           = var.acr_login_server
  container_image_repository = var.image_repository
  container_image_digest     = var.image_digest
  gateway_base_url           = var.gateway_base_url
  gateway_model_alias        = var.gateway_alias.name
  existing_agent             = var.existing_agent
}
module "gateway_access" {
  source             = "../modules/role-assignment"
  principal_id       = module.agent.agent_principal_id
  role_definition_id = "/subscriptions/${split("/", var.gateway_alias.id)[2]}/providers/Microsoft.Authorization/roleDefinitions/a6b68e3d-a1f0-4c60-8678-237c050cf4ea"
  scope_id           = var.gateway_alias.id
}
module "telemetry_access" {
  count              = var.application_insights_id == null ? 0 : 1
  source             = "../modules/role-assignment"
  principal_id       = module.agent.agent_principal_id
  role_definition_id = "/subscriptions/${split("/", var.application_insights_id)[2]}/providers/Microsoft.Authorization/roleDefinitions/3913510d-42f4-4e42-8a64-420c390055eb"
  scope_id           = var.application_insights_id
}
output "agent_principal_id" {
  value = module.agent.agent_principal_id
}
output "candidate_version" {
  value = module.agent.candidate_version
}
output "image_uri" {
  value = module.agent.image_uri
}
