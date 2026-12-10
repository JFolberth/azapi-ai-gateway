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

output "gateway_application_insights_id" {
  description = "Optional gateway-owned Application Insights component in this root's resource group."
  value       = var.telemetry == null ? null : module.gateway_application_insights[0].id
}

output "gateway_otlp" {
  description = "Service-returned DCR and endpoints; verify all fields are populated before enabling the exporter. Keep private."
  value       = var.telemetry == null ? null : module.gateway_application_insights[0].otlp
  sensitive   = true
}
