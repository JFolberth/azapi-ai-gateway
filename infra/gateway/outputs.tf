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
