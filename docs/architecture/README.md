# Architecture diagram

![Azure AI Gateway architecture](architecture.svg)

[Full-size SVG](architecture.svg) | [PNG](architecture.png) |
[Editable SVG source](architecture.source.svg)

This is the branch's **source architecture**, not a deployment inventory or
evidence that any optional telemetry path is emitting. It follows the
[root handoffs](../../README.md#root-handoffs-and-order) and
[walkthrough](../walkthrough.md). The default route is a single required alias,
gateway model and **Foundry** provider, not automatic multi-model routing.
Custom provider registration is an optional module capability only; no Custom
backend or Custom runtime authentication is depicted.

The gateway root also owns one federated tool server for Learn, Azure Updates
and MSRC, and the hosted runtime calls its separate gateway endpoint with its
own tool-server-scoped role. The diagram shows the Learn path only; see the
[MCP walkthrough](../walkthrough.md#microsoft-learn-mcp).

## Boundaries and identity

Four resource groups are declared by `infra/logging`, `infra/registry`,
`infra/foundry` and `infra/gateway`. The fifth independent root,
`infra/hosted-agent`, manages a logical agent through the Foundry project
data plane and its runtime role assignments. **It does not declare a separate
hosted-agent resource group.** Its green dashed box is a state/workload boundary,
not an asserted ARM placement or network perimeter. The native-OTLP DCR and
endpoints are service-managed; their card does not assert their resource-group
placement. Resource-group boxes are not private networks.

Project, runtime and gateway identities are distinct:

- The project identity uses the project ACR connection and `AcrPull` on the
  registry to pull the immutable image for the hosted workload. The image
  arrow is the delivery flow, not a claim that runtime identity authenticates
  to ACR. Build/push remains a separately approved operation outside Terraform.
- The runtime identity receives `AI Gateway User` on the **alias** and requests
  tokens for `https://ai.gateway.azure.com/.default`. The agent posts to the
  service-returned `/models/openai/v1/responses` route with the alias as model.
- The same runtime identity receives `AI Gateway Tools User` on the federated
  tool server and calls its separate service-returned MCP URL. Learn's public
  upstream endpoint receives documentation searches and fetches; Microsoft
  Release Communications receives Azure Updates queries; Microsoft Security
  Updates receives security-update lookup requests.
- The gateway identity receives `Foundry User` and
  `Cognitive Services OpenAI User` on the Foundry account in a second Foundry
  pass. Its provider uses the Cognitive Services managed-identity audience.

The optional deployment principal's project-scoped `Foundry User` grant is
control-plane/publication access, not runtime authentication, and is omitted
from the diagram for clarity. Each root uses its own remote-state key; backend
storage is a prerequisite supplied outside this repository, not a depicted
provisioned resource. No CI/GitHub Actions deployment is implied.

## Telemetry is conditional

Purple dashed arrows are **opt-in configuration paths**, not confirmed events.
The Foundry component exists independently of its optional project connection
and optional runtime ingestion grant. Those two grants use
`Monitoring Metrics Publisher` on the Foundry component; the diagram abbreviates
the runtime label to fit. A grant alone does not configure or prove emission.
Foundry telemetry goes through its own workspace-based Application Insights
destination to Log Analytics, not through the gateway's OTLP exporter.

The gateway-owned native-OTLP Application Insights component is optional. It
links to both shared workspaces and returns a DCR ID and full signal URLs.
The dotted component-to-ingestion arrow means **returned configuration**, not
a telemetry relay. Only after these fields are ready does a separately approved
second gateway pass enable export and grant the gateway identity
`Monitoring Metrics Publisher` on that DCR. The exporter sends logs/traces
to Log Analytics and metrics to the distinct Azure Monitor workspace.
The DCR/endpoints card represents this service-managed ingestion configuration,
not an independently declared Terraform DCR module.

The exporter does **not** persist a gateway Portal Application Insights
dashboard association. Neither co-location nor these arrows prove such an
association or cross-resource trace correlation.
ACR diagnostics also target Log Analytics; their arrow is omitted to keep the
main paths readable.

Gateway payload capture and host message-content capture default off; model
requests use `store=false`. This is not a guarantee of no host storage,
sensitive metadata or diagnostic data. Public-access configuration, ingestion,
correlation, runtime readiness and live availability require separate evidence.
Existing telemetry deployments need the walkthrough's separately approved
migration/cutover; the diagram does not authorize or imply a resource move.

## Official Azure icons and terms

Icons were downloaded from Microsoft's
[Azure Architecture Icons page](https://learn.microsoft.com/azure/architecture/icons/)
using its
[V25 SVG archive](https://arch-center.azureedge.net/icons/Azure_Public_Service_Icons_V25.zip)
on 2026-12-10. Original bytes are retained in `icons/`; the rendered SVG embeds
those same bytes as data URIs and needs no external files or network access.

Microsoft permits copying, distributing and displaying these icons in
architectural diagrams, training materials and documentation, reserving other
rights. These icon assets are **not relicensed under this repository's MIT
license**. Do not crop, rotate, flip, distort or repurpose them as a product logo.
Icons retain their original shapes and colors; product names are adjacent.
The Azure Monitor icon identifies the Azure Monitor workspace because V25 has
no dedicated Azure Monitor workspace icon. Alias, registered model and provider
cards represent gateway configuration resources, not invented service icons.

| Local asset | Official archive filename |
|---|---|
| `gateway.svg` | `037838045-icon-service-AI-Gateway.svg` |
| `foundry.svg` | `035746832-icon-service-AI-Foundry.svg` |
| `project.svg` | `036509415-icon-service-Foundry-Project.svg` |
| `models.svg` | `038470614-icon-service-Foundry-Models.svg` |
| `agent.svg` | `038470523-icon-service-Foundry-Agent-Service.svg` |
| `registry.svg` | `10105-icon-service-Container-Registries.svg` |
| `identity.svg` | `10227-icon-service-Managed-Identities.svg` |
| `insights.svg` | `00012-icon-service-Application-Insights.svg` |
| `dcr.svg` | `01857-icon-service-Data-Collection-Rules.svg` |
| `logs.svg` | `00009-icon-service-Log-Analytics-Workspaces.svg` |
| `monitor.svg` | `00001-icon-service-Monitor.svg` |

## Editing and rendering

Edit `architecture.source.svg`, keeping relative icon references and aspect
ratios intact. From the repository root:

```sh
python3 docs/architecture/render.py
rsvg-convert docs/architecture/architecture.svg \
  -o docs/architecture/architecture.png
```

The SVG is self-contained and editable; PNG provides a portable raster preview.
Rendering uses Python's standard library and an existing `rsvg-convert`
installation, not cloud services.

## Architecture evidence

The five root `main.tf` files and the hosted-agent, Application Insights,
gateway-provider and exporter modules are the placement/authentication source
of truth. Relevant official contracts and guidance:

- [AI Gateway documentation](https://ai.gateway.azure.com/docs)
- [Provider contract](https://learn.microsoft.com/rest/api/aigateway/ai-gateway-model-provider-resources/create-or-update?view=rest-aigateway-2026-11-01)
- [Alias contract](https://learn.microsoft.com/rest/api/aigateway/ai-gateway-alias-resources/create-or-update?view=rest-aigateway-2026-11-01)
- [Telemetry exporter contract](https://learn.microsoft.com/rest/api/aigateway/ai-gateway-telemetry-exporter-resources/create-or-update?view=rest-aigateway-2026-11-01)
- [Native OTLP ingestion](https://learn.microsoft.com/azure/azure-monitor/containers/opentelemetry-protocol-ingestion)
- [Hosted-agent Terraform deployment](https://learn.microsoft.com/azure/foundry/agents/how-to/deploy-hosted-agent-terraform)
