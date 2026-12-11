resource "azapi_resource" "this" {
  type      = "Microsoft.ApiManagement/aigateways/workspaces/modelProviders/models@2026-11-01"
  name      = var.name
  parent_id = var.provider_id
  # https://learn.microsoft.com/rest/api/aigateway/ai-gateway-model-resources/create-or-update?view=rest-aigateway-2026-11-01
  body = {
    properties = {
      displayName        = var.name
      supportedEndpoints = sort(tolist(var.supported_endpoints))
      deployment = {
        resourceId   = var.deployment_id
        modelName    = var.model_name
        modelVersion = var.model_version
      }
    }
  }
}
