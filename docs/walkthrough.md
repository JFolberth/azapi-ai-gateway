# Gateway and observability walkthrough

## Resources and request path

The registry holds an immutable agent image. Foundry's **project identity**
pulls it; the platform-created **agent runtime identity** calls the gateway
using an Entra token scoped to `https://ai.gateway.azure.com/.default`.
The runtime is a Responses host using Microsoft Agent Framework, an OpenAI
Responses client and the configured gateway alias. It uses no tools.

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
