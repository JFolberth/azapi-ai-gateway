# https://learn.microsoft.com/rest/api/aigateway/ai-gateway-tool-server-resources/create-or-update?view=rest-aigateway-2026-11-01
resource "azapi_resource" "this" {
  type      = "Microsoft.ApiManagement/aigateways/workspaces/toolServers@2026-11-01"
  name      = var.name
  parent_id = var.workspace_id
  body = {
    properties = merge(var.description == null ? {} : { description = var.description }, {
      displayName    = var.display_name
      toolServerType = "mcp"
      accessState    = "active"
      allowList      = var.allow_list
      blockList      = var.block_list
      endpoints = concat(
        [for endpoint in var.endpoints : {
          id        = endpoint.id
          namespace = endpoint.namespace
          kind      = "mcp"
          mode      = "failClosed"
          mcp = {
            endpoint  = { url = endpoint.url }
            transport = "streamableHttp"
          }
        } if endpoint.kind == "mcp"],
        [for endpoint in var.endpoints : {
          id        = endpoint.id
          namespace = endpoint.namespace
          kind      = "openApi"
          mode      = "failClosed"
          openApi = {
            specSource = {
              type          = "inline"
              contentBase64 = filebase64("${path.root}/${endpoint.openapi_spec_path}")
            }
          }
        } if endpoint.kind == "openApi"]
      )
    })
  }
  response_export_values = ["properties.gatewayEndpoints"]
}
