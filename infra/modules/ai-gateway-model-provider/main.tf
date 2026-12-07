resource "azapi_resource" "this" {
  type      = "Microsoft.ApiManagement/aigateways/workspaces/modelProviders@2026-11-01"
  name      = var.name
  parent_id = var.workspace_id
  # https://learn.microsoft.com/rest/api/aigateway/ai-gateway-model-provider-resources/create-or-update?view=rest-aigateway-2026-11-01
  body = {
    properties = {
      modelProviderType = "Foundry"
      displayName       = var.name
      foundry = {
        endpoint    = { url = var.endpoint }
        resourceIds = [var.account_id]
      }
      authentication = { managedIdentity = { resource = "https://cognitiveservices.azure.com/" } }
    }
  }
}
