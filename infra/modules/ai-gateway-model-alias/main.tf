locals {
  alias_backend_models = length(var.backend_models) > 0 ? var.backend_models : [
    {
      resource_id = var.model_id
      priority    = 0
      weight      = 100
    }
  ]
}

resource "azapi_resource" "this" {
  type      = "Microsoft.ApiManagement/aigateways/workspaces/aliases@2026-11-01"
  name      = var.name
  parent_id = var.workspace_id
  # https://learn.microsoft.com/en-us/rest/api/aigateway/ai-gateway-alias-resources/create-or-update?view=rest-aigateway-2026-11-01
  body = {
    properties = {
      aliasName = var.name
      backendModels = [
        for backend in local.alias_backend_models : {
          resourceId = backend.resource_id
          priority   = backend.priority
          weight     = backend.weight
        }
      ]
      selectionOrder = ["priority"]
    }
  }
}
