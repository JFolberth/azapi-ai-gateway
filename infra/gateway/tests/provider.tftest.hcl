mock_provider "azapi" {}

variables {
  subscription_id     = "00000000-0000-0000-0000-000000000001"
  tenant_id           = "00000000-0000-0000-0000-000000000002"
  location            = "swedencentral"
  resource_group_name = "example-rg"
  gateway_name        = "example-gateway"
  model_name          = "gpt-5-mini"
  alias_name          = "agent-model"
  backend = {
    account_id    = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/example-rg/providers/Microsoft.CognitiveServices/accounts/example-account"
    endpoint      = "https://example-account.cognitiveservices.azure.com/"
    deployment_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/example-rg/providers/Microsoft.CognitiveServices/accounts/example-account/deployments/gpt-5-mini"
    model_version = "2025-08-07"
  }
  policy_limits = {
    requests_per_minute = 10
    tokens_per_minute   = 10000
    monthly_cost_usd    = 10
  }
}

run "legacy_foundry_root" {
  command = plan
}

run "custom_root_handoff" {
  command = plan
  variables {
    provider_type = "Custom"
    provider_name = "custom-provider"
    custom_provider = {
      endpoint = "https://models.example.invalid/openai/v1"
      headers  = { api-key = "synthetic-test-value" }
    }
    backend = {
      deployment_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/example-rg/providers/Microsoft.CognitiveServices/accounts/example-account/deployments/gpt-5-mini"
      model_version = "2025-08-07"
    }
  }
}

run "reject_foundry_custom_configuration" {
  command = plan
  variables {
    custom_provider = {
      endpoint = "https://models.example.invalid/v1"
      headers  = {}
    }
  }
  expect_failures = [var.custom_provider]
}

run "reject_missing_custom_configuration" {
  command = plan
  variables {
    provider_type = "Custom"
    backend = {
      deployment_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/example-rg/providers/Microsoft.CognitiveServices/accounts/example-account/deployments/gpt-5-mini"
      model_version = "2025-08-07"
    }
  }
  expect_failures = [var.custom_provider]
}

run "reject_custom_foundry_configuration" {
  command = plan
  variables {
    provider_type = "Custom"
    custom_provider = {
      endpoint = "https://models.example.invalid/v1"
      headers  = {}
    }

  }
  expect_failures = [var.backend]
}

run "github_root_handoff" {
  command = plan
  variables {
    provider_type = "GitHub"
    provider_name = "github-provider"
    github_app = {
      app_id          = "12345"
      installation_id = "67890"
      private_key     = "synthetic-test-value-not-a-private-key"
    }
    backend = {
      deployment_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/example-rg/providers/Microsoft.CognitiveServices/accounts/example-account/deployments/gpt-5-mini"
      model_version = "2025-08-07"
    }
  }
}

run "reject_missing_github_configuration" {
  command = plan
  variables {
    provider_type = "GitHub"
    backend = {
      deployment_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/example-rg/providers/Microsoft.CognitiveServices/accounts/example-account/deployments/gpt-5-mini"
      model_version = "2025-08-07"
    }
  }
  expect_failures = [var.github_app]
}

run "reject_custom_github_configuration" {
  command = plan
  variables {
    provider_type = "Custom"
    custom_provider = {
      endpoint = "https://models.example.invalid/v1"
      headers  = {}
    }
    github_app = {
      app_id          = "12345"
      installation_id = "67890"
      private_key     = "synthetic-test-value-not-a-private-key"
    }
    backend = {
      deployment_id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/example-rg/providers/Microsoft.CognitiveServices/accounts/example-account/deployments/gpt-5-mini"
      model_version = "2025-08-07"
    }
  }
  expect_failures = [var.github_app]
}
