mock_provider "azapi" {}

variables {
  name         = "foundry-provider"
  workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/example-rg/providers/Microsoft.ApiManagement/aigateways/example-gateway/workspaces/default"
  account_id   = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/example-rg/providers/Microsoft.CognitiveServices/accounts/example-account"
  endpoint     = "https://example-account.cognitiveservices.azure.com/"
}

run "legacy_foundry_payload" {
  command = plan

  assert {
    condition = jsonencode(azapi_resource.this.body) == jsonencode({
      properties = {
        modelProviderType = "Foundry"
        displayName       = "foundry-provider"
        foundry = {
          endpoint    = { url = var.endpoint }
          resourceIds = [var.account_id]
        }
        authentication = { managedIdentity = { resource = "https://cognitiveservices.azure.com/" } }
      }
    })
    error_message = "Existing Foundry callers must retain the exact request, including managed identity and account/endpoint."
  }
}

run "custom_header_payload" {
  command = plan
  variables {
    provider_type = "Custom"
    account_id    = null
    endpoint      = "https://models.example.invalid/openai/v1"
    custom_headers = {
      api-key = "synthetic-test-value"
    }
  }
  assert {
    condition = jsonencode(azapi_resource.this.body) == jsonencode({
      properties = {
        modelProviderType = "Custom"
        displayName       = "foundry-provider"
        custom            = { endpoint = { url = var.endpoint } }
        authentication    = { headers = [{ name = "api-key", value = "synthetic-test-value" }] }
      }
    })
    error_message = "Custom must emit only its endpoint and explicit headers, never Foundry configuration or managed identity."
  }
}

run "custom_explicit_no_authentication" {
  command = plan
  variables {
    provider_type  = "Custom"
    account_id     = null
    endpoint       = "https://models.example.invalid/v1"
    custom_headers = {}
  }
  assert {
    condition     = !contains(keys(azapi_resource.this.body.properties), "authentication") && !contains(keys(azapi_resource.this.body.properties), "foundry")
    error_message = "Explicit empty Custom headers must omit authentication and the Foundry block."
  }
}

run "reject_unknown_provider" {
  command = plan
  variables {
    provider_type = "GitHub"
    account_id    = null
  }
  expect_failures = [var.provider_type]
}

run "reject_missing_foundry_account" {
  command = plan
  variables {
    account_id = null
  }
  expect_failures = [var.account_id]
}

run "reject_custom_foundry_account" {
  command = plan
  variables {
    provider_type  = "Custom"
    custom_headers = {}
  }
  expect_failures = [var.account_id]
}

run "reject_missing_custom_authentication_choice" {
  command = plan
  variables {
    provider_type = "Custom"
    account_id    = null
  }
  expect_failures = [var.custom_headers]
}

run "reject_foundry_custom_headers" {
  command = plan
  variables {
    custom_headers = {}
  }
  expect_failures = [var.custom_headers]
}

run "reject_custom_url_credentials" {
  command = plan
  variables {
    provider_type  = "Custom"
    account_id     = null
    endpoint       = "https://user:password@models.example.invalid/v1"
    custom_headers = {}
  }
  expect_failures = [var.endpoint]
}

run "reject_header_injection" {
  command = plan
  variables {
    provider_type = "Custom"
    account_id    = null
    custom_headers = {
      api-key = "synthetic\r\nInjected: value"
    }
  }
  expect_failures = [var.custom_headers]
}
