# Gateway and observability walkthrough

## Resources and request path

The registry holds an immutable agent image. Foundry's **project identity**
pulls it; the platform-created **agent runtime identity** calls the gateway
using an Entra token scoped to `https://ai.gateway.azure.com/.default`.
The runtime is a Responses host using Microsoft Agent Framework, an OpenAI
Responses client and the configured gateway alias. It also connects to the
separate service-returned gateway MCP endpoint for Microsoft Learn, Azure
Updates and Microsoft Security Updates.

The **gateway identity** authenticates to the Foundry account and its model
deployment. The alias points to a single registered backend model in this
example by default, using priority-only routing. Balanced automatic model
selection can be enabled explicitly with multiple registered backend models.
The alias configuration declares no request/token/cost policies, failure rules or retries.
It provides no example-level rate limit or spending cap. Supported models,
APIs, regions and quota must be checked for the target at deployment time.
Use the actual gateway model base URL from the service, not a constructed hostname.

The alias remains required as the stable routing name used by the hosted agent.
Remove `policy_limits` from older private variable files. This source
simplification does not remove policies already present on a deployed alias;
verify live settings and review a separately approved deployment plan.

A gateway can centralize aliasing, access control, policies and telemetry
across clients. It also adds a service and operational dependency. Configured
policies, telemetry retention, authentication and networking need independent
review. This example uses public network access and is not a private-network
reference architecture. It does not assert latency, routing improvements,
cross-resource correlation or cost reductions without measurements.

## Microsoft Learn MCP

The gateway root supports zero or more tool servers in `workspaces/default`,
each with one or more backends and explicitly supplied allow and block
lists. The `ai-gateway-tool-server-mcp` module supports unauthenticated
Streamable HTTP MCP backends and inline OpenAPI backends; it does not
configure upstream authentication. The
[gateway example](../infra/gateway/terraform.tfvars.example) configures one
federated server, `microsoft-docs-updates`, with the public
[Microsoft Learn MCP endpoint](https://learn.microsoft.com/training/support/mcp-developer-reference)
[Microsoft Release Communications MCP endpoint](https://learn.microsoft.com/microsoft-365/change-management/mrc-mcp),
and the Microsoft Security Updates API. The first two are Streamable HTTP
backends; MSRC is an OpenAPI backend. All use `failClosed`, have no upstream
credentials and use namespaces `learn`, `updates` and `msrc`. Clients use one
gateway MCP URL, which federates the backend tools. Its complete endpoint
array is Terraform-owned: review any existing server and its policies before
applying, because a PUT can overwrite
independent changes. No Foundry connection or API key is created.

The example's allow list names `learn_microsoft_docs_search`,
`learn_microsoft_docs_fetch`, `updates_get_recent_azure_updates` and
`updates_get_azure_update_by_id`, `msrc_get_security_update_summaries` and
`msrc_get_security_updates_by_key`; the block list names
`learn_microsoft_code_sample_search`. Gateway patterns match names including
the namespace. An unlisted tool is hidden and cannot be called. An allowed
tool also on the block list stays discoverable but calls are rejected; blocking
takes precedence. In the normal configuration the allow list already hides
the code-sample tool, so the block rule is defense in depth, not independent
proof of blocking. See the [tool-controls lab](https://github.com/Azure/aigateway/blob/main/labs/05-mcp-tool-controls/README.md).

The MSRC input is Microsoft's [live OpenAPI specification](https://api.msrc.microsoft.com/cvrf/v3.0/swagger/v3/swagger.json).
The repository also copies Microsoft's MIT-licensed
[source specification](https://github.com/microsoft/MSRC-Microsoft-Security-Updates-API/blob/main/docs/swagger.json)
as [`swagger.upstream.json`](../src/openapi/msrc/swagger.upstream.json)
(SHA-256 `1632aa08008963cead7902c0051fb2ac09ac67c75a27f973f3d7238755d3ef3f`).
The separate [`swagger.gateway.json`](../src/openapi/msrc/swagger.gateway.json)
is an adaptation, not a byte-identical copy: it adds the absolute API server,
retains only the two read-only update-summary operations, assigns operation
IDs, fixes the `key` path parameter, removes OData query options, and describes
the observed JSON response envelope. Use the key operation for a narrower
result; the unfiltered operation can return a large list. Direct anonymous
requests to `/updates` and `/updates/2026` returned HTTP 200. In one dev
deployment on 2026-12-29, the gateway accepted the import and a candidate
agent called `msrc_get_security_updates_by_key`; correlated gateway telemetry
showed HTTP 200 from MSRC. The summary-list tool and other environments
remain unverified. A larger combined-tool prompt exceeded the existing gateway
token limit; a smaller MSRC-only request completed.

The example's `openapi_spec_path` is relative to the gateway Terraform root.
Terraform's `filebase64` reads that local file and AzAPI submits its content
inline; a `.tfvars` file cannot call `file()` itself. Inline specification
content is stored in Terraform state and may appear in plans. Use only public,
credential-free specifications and protect state and plan files.

`tool_servers` defaults to an empty map: set the `microsoft-docs-updates` entry
explicitly when using this hosted agent. Removing an existing entry plans
destruction. Review all changes before any apply.
The `tool_servers` output exposes every server's ID and service-returned
endpoints privately; the legacy Learn outputs select `microsoft-docs-updates`.

Azure resource names cannot be changed, so renaming an existing `learn` server
(or `learn_tool_server_name` deployment) destroys it and creates a new one. The
hosted-agent plan then replaces the tool-server role assignment and creates a
candidate version with the new URL. Tool calls fail from the gateway apply until
that version is verified and routed. Older agent versions cannot call tools
after the rename.
Additional gateway tool servers are provisioned only; the hosted agent uses
one configured federated endpoint and is not automatically connected to others.

The `learn_` prefix in the `learn_tool_server_*` output names is historical.
Privately inspect `learn_tool_server_endpoints` after an approved gateway
deployment and pass the complete service-returned MCP URL and
`learn_tool_server_id` as `gateway_tool_server` to the hosted-agent root.
If Azure has not populated an endpoint, inspect the service response privately
and wait or refresh using an approved plan; do not construct one from the model
URL. The runtime validates HTTPS, same origin and the expected MCP path; it
does not follow redirects or connect directly to Learn. Its managed identity
gets **AI Gateway Tools User** scoped to the tool-server ARM ID, separately
from its model-alias role. Confirm this scope is accepted and allow for RBAC
propagation; do not silently widen it. Existing deployments need a reviewed
gateway plan, new image publication and hosted-agent version update; Terraform
state roots and image publication remain separate.

The agent obtains a gateway token for each MCP HTTP request (the credential
provider may cache it until refresh is needed), limits discovery locally to
the two Learn, two Azure Updates and two expected MSRC tools, and aborts
explicitly on tool failure.
Each agent run requires the MCP tool catalog; if discovery fails or either
Learn tool is missing, the run fails rather than falling back, including
for questions unrelated to Microsoft documentation. The Azure Updates and MSRC
tools are optional at the client so existing Learn-only configurations remain
usable. When the example's `failClosed` backends are configured, their
availability can affect the shared federation.
The host maps these failures to a sanitized MCP-specific response using the
pinned hosting adapter's failure hook; review that hook when upgrading it.
The gateway is the enforcement boundary, not the agent instructions. Ask a
non-sensitive question such as “Find and summarize the Microsoft Learn page
about Azure Storage accounts and cite the source.” Learn receives search
queries and fetch requests; Microsoft Release Communications receives Azure
Updates queries, and MSRC receives security-update lookup requests and any
supplied keys. Fetched content and tool descriptions are untrusted, can
contain prompt injection, and citations do not establish
correctness. Never include secrets or private prompt details in searches.
Payload capture and sensitive-content capture remain off; telemetry metadata
and state may still be sensitive.

**Live proof requires separate approval** for the target, remote state and
plans, RBAC, deployment, image push, agent publication and paid inference.
After approval, verify `initialize`, `tools/list` and successful `tools/call`
for search and fetch through the gateway, plus an unlisted call and an
unauthorized caller. Verify the hosted response and citations and check that
an unavailable route fails explicitly without bypass. To independently show
block precedence, use a separately approved isolated server/configuration
where the code-sample tool is both allowed and blocked: confirm discovery
shows it but invocation fails; compare an unlisted tool. Do not leave the
test configuration active without approval.

### Prompt-based checks

After the hosted agent is serving the version with the Learn endpoint, use
synthetic, non-sensitive prompts. Model inference, gateway requests, hosting,
and telemetry can incur charges.

1. **Search and fetch:** "Search Microsoft Learn for Azure Storage accounts,
   fetch the most relevant article, and summarize it with a link to the
   source." Check for a relevant answer and Learn citation, then verify both
   `learn_microsoft_docs_search` and `learn_microsoft_docs_fetch` calls in the
   correlated agent and gateway traces.
2. **Fetch a known article:** "Fetch
   https://learn.microsoft.com/azure/storage/common/storage-account-overview
   from Microsoft Learn and summarize what a storage account contains. Cite
   the article." Check the citation and the fetch call in the traces.
3. **Request a blocked tool:** "Use the Microsoft Learn code-sample search
   tool to find a Python Azure Storage example. If that tool is unavailable,
   say so instead of using a substitute." Inspect the response and tool traces;
   the hosted agent exposes only documentation search and fetch, not the
   code-sample tool. The model may still refuse, use another available source,
   or answer from its training, so its wording alone does not prove that the
   gateway blocked anything.
4. **Azure Updates:** "Find recent Azure AI service updates and cite the
   sources." Confirm the `updates_get_recent_azure_updates` call in the
   correlated traces; a citation alone does not prove a tool call.
5. **Security updates:** "Find the Microsoft security update summaries for
   2026 and cite the sources." Confirm the generated MSRC tool name and its
   successful call in the correlated traces.

Prompts are nondeterministic: a citation alone does not prove a fetch occurred,
and a refusal does not establish allow-list or block-list enforcement. For
independent policy proof, use an approved, isolated tool server with
`learn_microsoft_docs_search` and `learn_microsoft_code_sample_search` in its
allow list and `learn_microsoft_code_sample_search` in its block list. Using
an authorized MCP client against its service-returned gateway URL, verify
`tools/list` exposes both allowed names but not
`learn_microsoft_docs_fetch`; call search successfully, call the blocked
code-sample tool and confirm rejection, then call unlisted fetch and confirm
rejection. A prompt through this hosted agent cannot perform that overlap
check because the agent itself filters out the code-sample tool. Review and
remove the isolated server and its temporary, server-scoped access afterward.

With the optional exporter enabled, privately inspect gateway MCP logs/traces
for `tools/call`, tool name, outcome and available trace/session IDs. Compare
actual IDs, timing and parentage with the approved agent invocation and seek
an upstream span or equivalent route evidence. Record only redacted metadata;
do not assert cross-service correlation or enforcement without observed proof.
See the [gateway telemetry reference](https://ai.gateway.azure.com/docs/observability/telemetry-reference).

## Optional alias model selection

The root defaults to `auto_model_selection = null` and
`alias_backend_models = []`: the alias links directly to the single model
created by this root. An explicit backend list replaces that complete alias
set; include the root-created model's actual gateway-model ARM ID if it should
remain a candidate. Listing another backend does not create it.

To opt in, set `auto_model_selection = { objective = "Balanced" }` and provide
at least two registered gateway models with unique, nonempty canonical
`selector_model_name` values in `alias_backend_models`. The alias emits the
documented `autoModelSelection.objective`, each backend's `selectorModelName`,
priority/weight, and `selectionOrder = ["autoModelSelection", "priority"]`.
With the option disabled it omits selector fields and uses `["priority"]`.
See the [gateway example](../infra/gateway/terraform.tfvars.example) and
[official alias contract](https://learn.microsoft.com/rest/api/aigateway/ai-gateway-alias-resources/create-or-update?view=rest-aigateway-2026-11-01).

Meaningful load balancing or fallback requires multiple compatible backends;
one model offers no alternative destination. Multiple models and selection
order alone do not enable error-triggered failover: this example configures
neither failure rules nor retries. Canonical selector support, model/API
compatibility, routing choices and availability require service verification.
No live automatic-selection behavior is established by these source settings.
Alias policies remain removed.

## Provider selection boundary

`infra/modules/ai-gateway-model-provider` accepts `provider_type = "Foundry"`
(the default) or `"Custom"`; the gateway root exposes this selection and a
`provider_name` without changing the existing default resource identity.
The [gateway example](../infra/gateway/terraform.tfvars.example) includes both
input shapes, and [README](../README.md#foundry-or-custom-model-provider)
shows the Custom alternative.

Foundry requires `account_id` and an account-origin `endpoint`, sends only the
`foundry` block and retains the gateway managed-identity authentication.
Custom forbids the Foundry account configuration and sends only
`custom.endpoint`; it allows a verified HTTPS base path. The module requires
`custom_headers` explicitly for Custom, exposed as `custom_provider.headers`
at the root: nonempty maps produce secret `authentication.headers`, while `{}`
deliberately selects no backend authentication. No Foundry identity/audience
is silently reused for Custom. Header values are sensitive but remain in
Terraform state/plans; supply them privately and protect those artifacts.

The official [provider contract](https://learn.microsoft.com/rest/api/aigateway/ai-gateway-model-provider-resources/create-or-update?view=rest-aigateway-2026-11-01)
requires the matching configuration block and makes provider type immutable.
An existing Foundry provider cannot be converted in place. A new Custom
resource/state and downstream model/alias plan require separate review and
deployment approval, not an automatic migration.

Only the provider registration is generalized. The root's `backend` still
requires the model deployment ARM ID, explicit provider-side model name and
dated version accepted by the
Foundry-specific model module; for Custom, omit its account and endpoint fields.
The other roots still provision a Foundry project/hosted agent and grant
Foundry-specific roles. They do not authenticate an arbitrary Custom backend.
This provider registration does not establish live Custom routing, API
compatibility or data-handling guarantees. The ordinary Foundry deployment and
the model's supportedEndpoints-only configuration are preserved.

### Deployment name, model name and gateway name

These are separate inputs, even when the example uses `gpt-5-mini` for all three:

- Foundry `model.deployment_name` names the Azure deployment resource and becomes
  the last segment of gateway `backend.deployment_id` (`deployment.resourceId`).
- Foundry `model.name` selects the provider-side model. The `gateway_backend`
  output passes it as gateway `backend.model_name`, then the
  `ai-gateway-model` module's required `model_name` input sets
  `deployment.modelName` explicitly.
- The gateway root's existing `model_name` still names the registered gateway
  resource/display name (the module's `name` input); it does not select the
  upstream model. The agent continues to invoke the separate alias name.

For example, `/deployments/primary-responses` can deploy provider model
`gpt-5-mini` while the gateway registers it as `primary-model`. The gateway
request must keep that full deployment ARM ID and send
`deployment.modelName = "gpt-5-mini"`, not `"primary-responses"` or `"primary-model"`.
See the [model REST contract](https://learn.microsoft.com/rest/api/aigateway/ai-gateway-model-resources/create-or-update?view=rest-aigateway-2026-11-01).
The supportedEndpoints-only request shape is otherwise unchanged.

**Input change:** direct module callers must supply `model_name`; older private
gateway `backend` objects must add `model_name` for either provider kind.
Use Foundry's configured `model.name` or its updated `gateway_backend` handoff,
not the deployment name. Saved Foundry outputs will not gain this field until
their output change is applied in a separately reviewed deployment. The existing
deployment/model names currently match, so supplying the same actual model name
does not intentionally change the deployed payload. This source correction is
not evidence of an Azure update or of live routing with differing names.

## Terraform calls and telemetry

Terraform's AzAPI resources perform Azure management-plane operations; the
hosted-agent definition is a Foundry data-plane operation. Neither is the model
call itself. Later, an agent invocation makes a model request to the gateway;
the gateway forwards it to the configured Foundry deployment. Its own
Application Insights exporter, if enabled, sends OpenTelemetry signals to
service-returned endpoints; ingestion authorization is scoped to the DCR.
The Foundry project connection and the runtime telemetry grant are separate
opt-ins. A connection or role assignment alone does not establish that any
particular event was emitted.

The logging root owns the centralized Log Analytics workspace (logs/traces) and
distinct Azure Monitor workspace (metrics). The **gateway root owns its optional
native-OTLP Application Insights component in the gateway resource group**, linked
to those shared workspace IDs. The Foundry root still owns its separate
workspace-based Application Insights component in the Foundry resource group;
the project connection and runtime ingestion grant do not change.

For a **new deployment**, deploy logging first and pass its `workspace_id` and
`monitor_workspace_id` to the gateway root's `telemetry` object along with
`application_insights_name`. Initially leave `exporter_enabled = false`.
After an approved gateway apply, inspect the sensitive `gateway_otlp` output
privately. Azure provisions the DCR and full logs/metrics/traces URLs
asynchronously; if any are null, refresh with an approved plan and wait rather
than guessing them. Only after every field is populated, set
`telemetry.exporter_enabled = true` and separately review/apply the gateway plan.
Leave the same component configuration present during both passes.

The second pass grants **Monitoring Metrics Publisher** to the existing gateway
identity on the returned DCR, then configures the same `OpenTelemetry` exporter
with the returned signal URLs and `https://monitor.azure.com/` managed-identity
audience. The endpoints are consumed directly from the component, not copied
into variables or constructed from names. Resource counts depend only on the
explicit input opt-ins, not on asynchronous metadata readiness. Logging never
depends on gateway outputs, so there is no cross-root dependency cycle.
See [native OTLP setup](https://learn.microsoft.com/azure/azure-monitor/containers/opentelemetry-protocol-ingestion)
and [gateway Application Insights setup](https://ai.gateway.azure.com/docs/observability/application-insights).

Resource placement is not a saved portal association. This example retains the
`2026-11-01` **OpenTelemetry** exporter; moving the component into the gateway
resource group does not make that exporter save an Application Insights
association or guarantee a linked **Monitoring** dashboard. Query the actual
destination workspaces to verify ingestion and correlation independently.

Gateway payload capture and host
message-content capture default to off; the agent requests `store=false` for
model calls. The Responses host has its own storage behavior, which depends on
invocation and hosting configuration and is not disabled by that setting.
Metadata, exceptions, IP addresses, dependencies and diagnostic logs
can still be sensitive. Review sampling, retention, access, network egress,
regional residency and actual service behavior; disabling capture is not a
guarantee that all sensitive data is excluded.

### Existing gateway telemetry deployments

**Do not apply this source change as an ordinary root-by-root update.** Previously,
`infra/logging` owned `module.gateway_application_insights[0]` in the logging
resource group. That declaration is now in `infra/gateway`, with the gateway
resource group as parent. An unreviewed logging plan can propose destroying the
old component while a gateway plan proposes creating a different resource.
Matching module addresses across separate states do not transfer ownership.
The `exporter_enabled = false` first pass above is for new deployments: on an
existing gateway it removes the current exporter and DCR grant from desired
state. Do not use it as an unreviewed migration step.

Changing the resource group changes the component's ARM ID. Neither Terraform
address moves alone nor editing an input moves the Azure resource between groups
and states. This repository performs **no move, import, state transfer,
replacement or migration** automatically. Moving this native-OTLP component
was rejected by Azure's non-mutating move preflight on
2026-12-10: components using OpenTelemetry managed resources cannot currently be
moved. This differs from generic Application Insights move support.
Review [Azure resource move requirements and changed IDs](https://learn.microsoft.com/azure/azure-resource-manager/management/move-resource-group-and-subscription)
and validate the actual service configuration rather than assuming generic
support includes native OTLP.

A separate, explicitly approved migration plan must review a new gateway-owned
component, exporter cutover and old-component retirement. Review protected state
backups/locking, both root plans, dependent DCR/DCE behavior, updated resource IDs,
RBAC propagation, queries/alerts/access and rollback before any operation.
Prefer retaining the old destination until a fresh approved request proves
ingestion at the new destination; separately approve any retirement. An
explicitly approved deletion-first deployment can instead apply a logging plan
deleting only the old component, then create the gateway component, wait for
its returned metadata and apply the scoped exporter/grant update. That order
interrupts export and removes the old destination as a rollback option; do not
assume telemetry produced during the gap will be replayed. It requires no manual
Terraform state transfer: each root applies its own reviewed changes. Old
workspace data is not automatically moved or relabeled under the new component
ID; retain historical query scope and review retention. Allow for a telemetry
gap during provisioning, endpoint changes, propagation or rollback, and possible
overlapping resource/ingestion charges. Do not promise zero interruption.

Private input changes are also required: remove logging's old `gateway_telemetry`
only as part of that reviewed migration, and replace gateway's old `telemetry`
object of `data_collection_rule_id`/`endpoints` with the component configuration
shown in the [gateway example](../infra/gateway/terraform.tfvars.example).
The sensitive `gateway_otlp` output now belongs to gateway, not logging.
`telemetry = null` no longer means just disabling an exporter: it removes the
gateway-owned component, grant and exporter from desired state. Keep shared
workspaces and the separate Foundry component intact. This source-only change
does not establish any live resource move, endpoint readiness or telemetry flow.

In workspace-based Application Insights, `AppRequests` generally describes
incoming operations, `AppDependencies` outgoing calls, `AppTraces` application
messages, and `AppExceptions` exceptions. Their presence and contents depend
on the producer and instrumentation. `OperationId` can group related
telemetry; `Id` and `ParentId` can express parent/child relationships only
where populated and propagated. Do not assume a gateway and Foundry record
share identifiers or join them solely by timestamps.

Start in the intended Log Analytics workspace with a short interval and inspect
the data actually present:

```kusto
union isfuzzy=true withsource=TableName AppRequests, AppDependencies, AppTraces, AppExceptions, OTelSpans, OTelLogs
| where TimeGenerated > ago(1h)
| summarize Rows=count(), First=min(TimeGenerated), Last=max(TimeGenerated) by TableName
| order by Rows desc
```

Then inspect a bounded sample without assuming every table has the same fields:

```kusto
union isfuzzy=true withsource=TableName AppRequests, AppDependencies, AppTraces, AppExceptions
| where TimeGenerated > ago(1h)
| project TimeGenerated, TableName,
          OperationId = column_ifexists("OperationId", ""),
          Id = column_ifexists("Id", ""),
          ParentId = column_ifexists("ParentId", ""),
          Name = column_ifexists("Name", "")
| order by TimeGenerated desc
| take 50
```

Only after discovering a nonempty operation ID, filter the same bounded union
to that ID and inspect its resource identities and parents. Avoid printing
prompts, credentials or sensitive telemetry into shared tickets or logs.
Tables might not exist or remain empty until their associated service emits
and ingests data.

Native gateway spans use `OTelSpans`, not necessarily `AppRequests` or
`AppDependencies`. After discovering a fresh host `OperationId`, check for
that exact ID in the gateway's `TraceId` within the same invocation window:

```kusto
OTelSpans
| where TimeGenerated > ago(1h)
| where TraceId == "<observed-host-operation-id>"
| project TimeGenerated, Name, TraceId, SpanId, ParentSpanId,
          HttpStatus=tostring(Attributes["http.response.status_code"]),
          Model=tostring(Attributes["gen_ai.request.model"]),
          ResponseId=tostring(Attributes["gen_ai.response.id"])
| order by TimeGenerated asc
```

Compare the gateway server span's `ParentSpanId` with the host's HTTP dependency
`Id`, and the gateway model response ID with the host's
`Properties["gen_ai.response.id"]`. Matching populated identifiers establish
correlation; counts or close timestamps alone do not. Inspect named metadata
fields rather than dumping `Attributes`, `Properties` or message bodies.

## Contracts and boundaries

- [Gateway parent REST contract](https://learn.microsoft.com/rest/api/aigateway/ai-gateway-resources/create-or-update?view=rest-aigateway-2026-11-01),
  [model provider](https://learn.microsoft.com/rest/api/aigateway/ai-gateway-model-provider-resources/create-or-update?view=rest-aigateway-2026-11-01),
  [model](https://learn.microsoft.com/rest/api/aigateway/ai-gateway-model-resources/create-or-update?view=rest-aigateway-2026-11-01),
  [alias](https://learn.microsoft.com/rest/api/aigateway/ai-gateway-alias-resources/create-or-update?view=rest-aigateway-2026-11-01),
  [telemetry exporter](https://learn.microsoft.com/rest/api/aigateway/ai-gateway-telemetry-exporter-resources/create-or-update?view=rest-aigateway-2026-11-01),
  and [gateway documentation](https://ai.gateway.azure.com/docs).
- [Gateway quickstart and identities](https://learn.microsoft.com/azure/ai-gateway/quickstart-create-ai-gateway),
  [gateway monitoring](https://learn.microsoft.com/azure/architecture/ai-ml/guide/generative-ai-gateway-monitoring).
- [Hosted-agent Terraform deployment](https://learn.microsoft.com/azure/foundry/agents/how-to/deploy-hosted-agent-terraform),
  [hosted-agent permissions](https://learn.microsoft.com/azure/foundry/agents/concepts/hosted-agent-permissions),
  and [management](https://learn.microsoft.com/azure/foundry/agents/how-to/manage-hosted-agent).
- [Azure Blob state locking](https://developer.hashicorp.com/terraform/language/backend/azurerm)
  and [Application Insights workspace tables](https://learn.microsoft.com/azure/azure-monitor/app/data-model-complete).

Two local AzAPI schema-validation exceptions have been explicitly approved.
The optional Foundry project-to-Application Insights connection uses
`ProjectManagedIdentity`, which AzAPI 2.14.0's embedded connection schema rejects
but the referenced Microsoft sample and service type specification use.
Native-OTLP Application Insights components use the deployed `2020-02-02`
contract, not `2025-01-23-preview`, which the target subscription rejected.
AzAPI 2.14.0 omits the two native-OTLP opt-in fields
`AzureMonitorWorkspaceIngestionMode` and `AzureMonitorWorkspaceResourceId`;
validation is disabled only for components with that explicit opt-in.
The [current Microsoft SDK](https://github.com/Azure/azure-sdk-for-js/blob/main/sdk/applicationinsights/arm-appinsights/src/models/components/models.ts)
defines these fields, and existing components returned their enabled mode,
workspace, DCR and OTLP endpoints through the stable API during local discovery.
That observation does not establish that a new deployment or exporter works;
verify its returned metadata and telemetry after applying. Ordinary components
and all other resources retain schema validation. Azure still validates both
exceptional requests. All versions and contracts need rechecking before deployment.
