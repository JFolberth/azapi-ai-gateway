module "agent" {
  source                     = "../modules/hosted-agent"
  project_endpoint           = var.project_endpoint
  agent_name                 = var.agent_name
  acr_login_server           = var.acr_login_server
  container_image_repository = var.image_repository
  container_image_digest     = var.image_digest
  gateway_base_url           = var.gateway_base_url
  gateway_model_alias        = var.gateway_alias.name
  gateway_mcp_url            = var.gateway_tool_server.endpoint
  existing_agent             = var.existing_agent
  rai_policy_id              = var.rai_policy_id
}

module "gateway_access" {
  source             = "../modules/role-assignment"
  principal_id       = module.agent.agent_principal_id
  role_definition_id = "/subscriptions/${split("/", var.gateway_alias.id)[2]}/providers/Microsoft.Authorization/roleDefinitions/a6b68e3d-a1f0-4c60-8678-237c050cf4ea"
  scope_id           = var.gateway_alias.id
}

module "gateway_tools_access" {
  source       = "../modules/role-assignment"
  principal_id = module.agent.agent_principal_id
  # AI Gateway Tools User: invoke tools only on the named tool server.
  role_definition_id = "/subscriptions/${split("/", var.gateway_tool_server.id)[2]}/providers/Microsoft.Authorization/roleDefinitions/dce03f8d-857f-4e40-a90d-67770fa6ecd2"
  scope_id           = var.gateway_tool_server.id
}

module "telemetry_access" {
  count              = var.application_insights_id == null ? 0 : 1
  source             = "../modules/role-assignment"
  principal_id       = module.agent.agent_principal_id
  role_definition_id = "/subscriptions/${split("/", var.application_insights_id)[2]}/providers/Microsoft.Authorization/roleDefinitions/3913510d-42f4-4e42-8a64-420c390055eb"
  scope_id           = var.application_insights_id
}
