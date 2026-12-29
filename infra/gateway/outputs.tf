output "alias_id" {
  value = module.alias.id
}

output "alias_name" {
  value = module.alias.name
}

output "gateway_hostname" {
  description = "Service-returned hostname; obtain the complete model route from Azure."
  value       = module.gateway.hostname
  sensitive   = true
}

output "gateway_principal_id" {
  value = module.gateway.principal_id
}

output "learn_tool_server_id" {
  value = try(module.tool_server["microsoft-docs-updates"].id, null)
}

output "learn_tool_server_name" {
  value = try(module.tool_server["microsoft-docs-updates"].name, null)
}

output "learn_tool_server_endpoints" {
  description = "Service-returned MCP invocation URLs; inspect privately and use the complete URL."
  value       = try(module.tool_server["microsoft-docs-updates"].gateway_endpoints, null)
  sensitive   = true
}

output "tool_servers" {
  description = "Tool server IDs, names and service-returned invocation endpoints by configured server name."
  value = {
    for name, server in module.tool_server : name => {
      id                = server.id
      name              = server.name
      gateway_endpoints = server.gateway_endpoints
    }
  }
  sensitive = true
}

output "gateway_application_insights_id" {
  description = "Optional gateway-owned Application Insights component in this root's resource group."
  value       = var.telemetry == null ? null : module.gateway_application_insights[0].id
}

output "gateway_otlp" {
  description = "Service-returned DCR and endpoints; verify all fields are populated before enabling the exporter. Keep private."
  value       = var.telemetry == null ? null : module.gateway_application_insights[0].otlp
  sensitive   = true
}
