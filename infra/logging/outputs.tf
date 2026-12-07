output "gateway_otlp" {
  description = "Service-returned DCR and endpoints; may remain null until Azure finishes provisioning."
  value       = var.gateway_telemetry == null ? null : module.gateway_application_insights[0].otlp
  sensitive   = true
}

output "monitor_workspace_id" {
  value = module.monitor_workspace.id
}

output "workspace_id" {
  value = module.workspace.id
}
