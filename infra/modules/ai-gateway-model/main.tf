resource "azapi_resource" "this" {
  type      = "Microsoft.ApiManagement/aigateways/workspaces/modelProviders/models@2026-11-01"
  name      = var.name
  parent_id = var.provider_id
  # https://learn.microsoft.com/rest/api/aigateway/ai-gateway-model-resources/create-or-update?view=rest-aigateway-2026-11-01
  body = {
    properties = {
      displayName        = var.name
      supportedEndpoints = sort(tolist(var.supported_endpoints))
      endpoints = [for endpoint in sort(tolist(var.supported_endpoints)) : {
        api  = trimprefix(endpoint, "/openai/")
        path = endpoint
      }]
      deployment = {
        resourceId   = var.deployment_id
        modelName    = reverse(split("/", var.deployment_id))[0]
        modelVersion = var.model_version
      }
    }
  }
}
