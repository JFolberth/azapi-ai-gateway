output "id" {
  value = azapi_resource.this.id
}

output "name" {
  value = azapi_resource.this.name
}

output "gateway_endpoints" {
  description = "Service-returned invocation endpoints; select the complete MCP URL privately."
  value       = try(azapi_resource.this.output.properties.gatewayEndpoints, null)
  sensitive   = true
}
