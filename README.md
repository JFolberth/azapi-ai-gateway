# AzAPI AI Gateway example

This example connects a model-only Microsoft Foundry hosted agent to a Foundry
model through Azure AI Gateway. Terraform uses AzAPI and separates logging,
registry, Foundry, gateway and hosted-agent state. No tools or MCP servers are
configured. See the [walkthrough](docs/walkthrough.md) for request flow,
telemetry queries, limitations and source links.

The hosting framework's pinned transitive dependencies include MCP libraries;
this example does not configure or use MCP.

**Status:** This is an infrastructure example, not a deployed service. A
successful local Terraform validation does not prove Azure accepts a deployment,
that a model is available, or that telemetry is emitted. Review the current
service contracts, region, quota, pricing, privacy and permissions before any
cloud changes. This repository does not provision remote state or migrate it.

## Prerequisites

- Terraform 1.11 or later and Azure permissions to create the selected
  resources and scoped role assignments; required resource providers must
  already be registered.
- An independently created Azure Blob backend for each environment. Use
  encryption, restricted access, Entra ID authentication and Blob leases for
  state locking. Do not share a storage account across environments; use a
  separate key for each root within each account. State and plans can contain
  sensitive values even when Terraform marks them sensitive.
- A region and model/version/SKU/capacity supported by the selected Azure
  subscription. Azure AI Gateway availability and Foundry hosted-agent support
  can vary by region and change over time.
- Python 3.12 and a container builder for the agent image. Publishing an image,
  provisioning, and invoking a model require separate approval for the actual
  target, costs and data exposure.

Each root accepts explicit `subscription_id`, `tenant_id` and optional
non-sensitive `tags`. Only sanitized examples are checked in, not private
environment values. Store private variable files and backend configuration
outside version control.

Each root keeps its own backend, provider, version, variable and output files:
the repeated settings are intentional because Terraform initializes roots and
their state independently. This matches the source repository's file layout.

## Sample variable files

Each root has a non-auto-loaded `terraform.tfvars.example` containing all its
required inputs and relevant optional settings:

| Root | Template | Values handed off from earlier roots |
|---|---|---|
| Logging | [logging example](infra/logging/terraform.tfvars.example) | None |
| Registry | [registry example](infra/registry/terraform.tfvars.example) | Logging `workspace_id` |
| Foundry | [Foundry example](infra/foundry/terraform.tfvars.example) | Logging `workspace_id`; registry `registry_id` / `login_server`; gateway principal on the second pass |
| Gateway | [gateway example](infra/gateway/terraform.tfvars.example) | Foundry `gateway_backend`; optional logging `gateway_otlp` |
| Hosted agent | [hosted-agent example](infra/hosted-agent/terraform.tfvars.example) | Registry login hostname; gateway alias outputs; optional Foundry `application_insights_id` |

Copy each template to a private file such as `dev.tfvars`. Replace every
`<...>` placeholder, choose your own resource names (globally unique where
marked), and keep subscription/tenant, region and tags consistent for the
intended environment. Resource-group and project names are illustrative too.
The model settings illustrate `gpt-5-mini`, version `2025-08-07`, capacity 10;
they are not a current availability, quota, price or data-residency guarantee.

Telemetry and deployer-access opt-ins default to `null` or `false` in the
templates; commented object shapes show what an approved opt-in requires.
Native gateway telemetry requires both the logging component and gateway
exporter opt-ins. Project telemetry and the runtime ingestion grant are
separate. Use actual root outputs and Azure-returned metadata for IDs/endpoints,
not placeholder text or constructed URLs. Obtain the project endpoint, alias
model base URL, existing RAI policy ID and separately published image digest
before configuring the hosted agent.

For example, from the repository root:

```sh
cp infra/logging/terraform.tfvars.example infra/logging/dev.tfvars
# Edit the ignored copy and replace every placeholder before proceeding.
# Only after target, costs and the existing remote backend are approved:
terraform -chdir=infra/logging init -backend-config=/secure/path/logging.backend.hcl
terraform -chdir=infra/logging plan -input=false -var-file=dev.tfvars
```

Repeat with each root's own template and distinct remote-state key, following
the [root handoff order](#root-handoffs-and-order). With `-chdir`, the relative
`-var-file` path is resolved inside that root. Backend settings are supplied
separately, never as workload variables. Existing ignore rules keep private
`*.tfvars`, `*.tfvars.json`, state, plans and `*.backend.hcl` out of git while
allowing the `.tfvars.example` templates to be tracked.

Terraform does not load `.tfvars.example` or `dev.tfvars` automatically; select
the edited private file explicitly with `-var-file`. Editing a checked-in
example does not change deployed infrastructure. No sample file authorizes
an apply, backend migration, image push or model invocation.

## Local checks

The following only installs Terraform providers and modules locally; it does not
initialize a real backend or write Azure state:

```sh
terraform fmt -recursive -check infra
for root in logging registry foundry gateway hosted-agent; do
  terraform -chdir="infra/$root" init -backend=false
  terraform -chdir="infra/$root" validate
done
python3.12 -m py_compile src/agent/main.py
```

Provider selection has offline plan tests using Terraform's mocked AzAPI
provider (no Azure credentials or model calls):

```sh
terraform -chdir=infra/modules/ai-gateway-model-provider init -backend=false
terraform -chdir=infra/modules/ai-gateway-model-provider test
terraform -chdir=infra/gateway test
```

After an explicitly approved backend and target are selected, initialize each
root separately with its own reviewed backend configuration and state key. Do
not reuse the backend-free local initialization for a real deployment; run
`terraform init` with the intended backend configuration first. Review each
plan, including any role assignment and sensitive state, before applying.

## Root handoffs and order

Inputs below are variable names, not values to copy from another environment.
Use actual Azure-returned IDs, endpoints and image digest; do not infer service
URLs from resource names.

1. **`infra/logging`** takes `location`, `resource_group_name`,
   `workspace_name`, `monitor_workspace_name`, and optionally `retention_days`.
   Outputs `workspace_id` and `monitor_workspace_id`. To opt into native OTLP,
   set `gateway_telemetry = { application_insights_name = "<name>" }`.
   `gateway_otlp` can contain null values while Azure provisions its DCR and
   endpoints; refresh and verify those service-returned values before use.
2. **`infra/registry`** takes its own `location`, `resource_group_name`,
   `registry_name`, `sku`, and logging `workspace_id`. Pass `registry_id` and
   `login_server` to Foundry. It creates a registry in legacy RBAC mode;
   the Foundry root rejects a registry configured for ABAC.
3. **`infra/foundry`** takes `location`, `resource_group_name`, `account_name`,
   `project_name`, `workspace_id`, `application_insights_name`,
   `registry = { id, login_server }`, and
   `model = { deployment_name, name, version, capacity }`. Choose the model
   explicitly. It creates the project, model, image-pull connection and
   project `AcrPull` grant. The gateway identity does not yet exist: leave
   `gateway_principal_id` unset initially. Project telemetry is separately
   opted in with `project_telemetry_enabled`; its connection stores sensitive
   metadata in state. Output `gateway_backend` is the gateway input.
   If the approved deployment identity lacks Foundry data-plane access, supply
   `deployment_principal = { id = "<object-id>", type = "User" }` (or
   `"ServicePrincipal"`). This optional assignment grants Foundry User only on
   the project; Azure Owner alone cannot create or invoke agents. Wait for
   authorization propagation. Project creation precedes model deployment to
   avoid concurrent-write conflicts on the parent account.
4. **`infra/gateway`** takes `location`, `resource_group_name`, `gateway_name`,
   `backend` from Foundry's `gateway_backend`, `model_name`, `alias_name`, and
   `policy_limits = { requests_per_minute, tokens_per_minute,
   monthly_cost_usd }`. An optional `gateway_sku` must be supported by the
   target service. If explicitly opting into telemetry, set `telemetry` to the
   fully populated logging `gateway_otlp` output; the gateway identity receives
   a scoped DCR publisher grant. Payload capture remains off. Output
   `gateway_principal_id`, `alias_id`, and `alias_name`. The gateway model sends
   the `supported_endpoints` module input as `supportedEndpoints`, defaulting to
   `["/openai/v1/responses"]`, and omits the separate `endpoints` API-mapping
   property from the request. Read the alias's service-returned
   `properties.gatewayEndpoints` to obtain the complete model base URL;
   the hostname output is sensitive and is not the full model route.

   **Endpoint omission caveat:** an in-place update omitting both `endpoints`
   and `supportedEndpoints` was rejected by the deployed service with HTTP 400
   `ValidationError`: `supportedEndpoints is required.` The model was unchanged.
   A subsequent in-place update explicitly including `supportedEndpoints` while
   omitting `endpoints` succeeded, and a fresh hosted-agent request and correlated
   telemetry verified routing. Azure still returned the prior `v1/responses`
   to `/openai/v1/responses` mapping; this cannot distinguish preservation from
   synthesis, or prove mapping-free routing. The alias's returned capability
   changed from `v1/responses` to `/openai/v1/responses`. These update tests do
   not establish fresh-create behavior without explicit mappings.
5. Reapply **Foundry** with the gateway principal as `gateway_principal_id`.
   This grants the gateway identity Foundry User and Cognitive Services OpenAI
   User on the account. Wait for authorization propagation before testing.
6. Build a Linux AMD64 image from `src/agent` and publish it to the selected
   registry only after approval. Record the resulting immutable `sha256:...`
   digest. **`infra/hosted-agent`** takes the actual Foundry
   `project_endpoint`, `agent_name`, `acr_login_server`, `image_repository`,
   `image_digest`, reviewed `gateway_base_url`, `rai_policy_id`, and
   `gateway_alias = { id, name }`. The service-returned base URL ends in
   `/models/openai/v1`; a trailing slash is optional. Optionally pass the Foundry
   `application_insights_id` to grant the runtime identity telemetry ingestion.
   The Terraform resource creates an agent version and authorizes its runtime
   identity on the alias; verify the returned candidate version and image, then
   use the current [hosted-agent management guidance](https://learn.microsoft.com/azure/foundry/agents/how-to/manage-hosted-agent)
   to inspect and select a serving version. `candidate_version` is not proof
   of readiness or successful promotion. For updates, set `existing_agent`
   to verify that the platform-created runtime identity has not changed.
   Verify that the full account-scoped `rai_policy_id` actually exists before
   publication; for example, list the account's policies and select its
   `Microsoft.DefaultV2` policy if approved. The target service rejected an
   empty `rai_config`, so the policy ID is required rather than relying on an
   implicit default. A returned policy reference is not proof of live filtering.

The registry root creates the legacy-RBAC registry assumed by the Foundry root.
Both project and runtime identities are distinct from the gateway identity.
No live deployment, backend initialization, model invocation or promotion is
performed by these instructions automatically.

For an approved organizational Python mirror, the Dockerfile accepts a
credential-free `PIP_INDEX_URL` build argument. Discover its value from trusted
pip configuration instead of guessing it. Keep TLS verification and
`--require-hashes` enabled; never put credentials in build arguments, source,
image layers or logs. Host pip configuration is not automatically inherited
by Docker builds.

## Foundry, Custom or GitHub model provider

The gateway root exposes `provider_type` (`"Foundry"` by default, `"Custom"` or
`"GitHub"`) and
`provider_name` (`"foundry-provider"` by default). Existing `backend` objects
from Foundry remain compatible: the provider sends only `foundry`, including
the account resource ID and service-returned endpoint, with the same gateway
managed-identity audience `https://cognitiveservices.azure.com/`.

For a **new, separately reviewed Custom provider**, replace the corresponding
assignments in the [gateway example](infra/gateway/terraform.tfvars.example):

```hcl
provider_type = "Custom"
provider_name = "custom-provider"
custom_provider = {
  endpoint = "<PASTE_VERIFIED_CUSTOM_HTTPS_BASE_URL>"
  headers  = {} # Explicit no-auth choice, only for a reviewed backend.
}
backend = {
  deployment_id = "<PASTE_COMPATIBLE_FOUNDRY_MODEL_DEPLOYMENT_ARM_ID>"
  model_version = "2025-08-07"
}
```

Custom sends only `custom.endpoint`; Foundry account/endpoint fields must be
omitted from `backend`. The Custom base URL may include a path; it must use
HTTPS without embedded credentials, query strings or fragments. For backend
header authentication, supply `custom_provider.headers` privately as a
header-name/value map (for example `api-key`). Nonempty headers produce
`authentication.headers`; `{}` explicitly omits authentication. Foundry
rejects Custom settings, and Custom requires an explicit authentication choice.
Sensitive markings redact values but **do not remove credentials from
Terraform state or saved plans**. Do not commit header values or show plans
in shared logs. Custom managed-identity authentication is not implemented;
the [REST contract](https://learn.microsoft.com/rest/api/aigateway/ai-gateway-model-provider-resources/create-or-update?view=rest-aigateway-2026-11-01)
documents that configuration for Foundry.

For a **new GitHub provider**, select `provider_type = "GitHub"` and a distinct
`provider_name`, omit `backend.account_id`/`backend.endpoint`, and leave
`custom_provider = null`. Supply the typed `github_app` object privately:

```hcl
github_app = {
  app_id          = "<SUPPLY_GITHUB_APP_ID_PRIVATELY>"
  installation_id = "<SUPPLY_GITHUB_INSTALLATION_ID_PRIVATELY>"
  private_key     = "<SUPPLY_GITHUB_APP_PRIVATE_KEY_PRIVATELY>"
}
```

GitHub emits `authentication.githubApp` with `appId`, `installationId` and
`privateKey`, and neither `foundry`, `custom`, endpoint nor header authentication.
There is no invented `github` configuration block or hardcoded GitHub URL.
The [official ARM/AzAPI schema](https://learn.microsoft.com/azure/templates/microsoft.apimanagement/2026-11-01/aigateways/workspaces/modelproviders)
documents these fields. This implementation uses GitHub App authentication;
it does not guess PAT headers or synthesize bearer tokens. All three fields
must be nonempty; key validity/permissions require independent verification.
Other provider kinds reject `github_app`. Private keys are redacted but remain
in Terraform state/plans; never commit them.

The service's provider kind **cannot be changed after creation**. Do not switch
the kind on an existing resource or assume changing its name is safe: review
the resulting plan and obtain separate approval for any new/replaced resources.
The current deployment remains Foundry. Custom and GitHub payloads are checked
offline, not verified against live backends of those kinds.

This is provider-module selection, **not an entirely provider-agnostic sample**.
The gateway model module still requires a Cognitive Services deployment ARM ID
and dated model version; the Foundry and hosted-agent roots, Responses protocol
and Foundry-specific RBAC handoff remain unchanged. Custom and GitHub selections
still need that model metadata in this root. Review non-Foundry API/model
compatibility, backend authentication and egress/privacy independently.
See the [walkthrough](docs/walkthrough.md#provider-selection-boundary).

## Licensing

Source-derived material retains the [MIT license](LICENSE); see
[third-party notices](THIRD_PARTY_NOTICES.md) for referenced Microsoft samples.
