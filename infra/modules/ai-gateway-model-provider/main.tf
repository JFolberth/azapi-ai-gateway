resource "azapi_resource" "this" {
  type      = "Microsoft.ApiManagement/aigateways/workspaces/modelProviders@2026-11-01"
  name      = var.name
  parent_id = var.workspace_id
  # https://learn.microsoft.com/rest/api/aigateway/ai-gateway-model-provider-resources/create-or-update?view=rest-aigateway-2026-11-01
  body = {
    properties = merge(
      {
        modelProviderType = var.provider_type
        displayName       = var.name
      },
      { for key, value in {
        foundry = {
          endpoint    = { url = var.endpoint }
          resourceIds = [var.account_id]
        }
        authentication = { managedIdentity = { resource = "https://cognitiveservices.azure.com/" } }
      } : key => value if var.provider_type == "Foundry" },
      { for key, value in {
        custom = {
          endpoint = { url = var.endpoint }
        }
      } : key => value if var.provider_type == "Custom" },
      { for key, value in {
        authentication = {
          githubApp = var.github_app == null ? null : {
            appId          = var.github_app.app_id
            installationId = var.github_app.installation_id
            privateKey     = var.github_app.private_key
          }
        }
      } : key => value if var.provider_type == "GitHub" },
      # Only header presence controls payload shape; values remain sensitive.
      { for key, value in {
        authentication = {
          headers = [for name, value in coalesce(var.custom_headers, {}) : {
            name  = name
            value = value
          }]
        }
      } : key => value if var.provider_type == "Custom" && nonsensitive(length(coalesce(var.custom_headers, {})) > 0) }
    )
  }
}
