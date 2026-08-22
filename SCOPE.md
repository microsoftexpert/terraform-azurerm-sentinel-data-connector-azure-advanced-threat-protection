# SCOPE — terraform-azurerm-sentinel-data-connector-azure-advanced-threat-protection

## Design intent

Connects ****Microsoft Defender for Identity** (the product the resource still calls Azure Advanced Threat Protection)** to Microsoft Sentinel, so that Defender for Identity's alerts about on-premises Active Directory attacks land in the workspace and can be promoted into incidents.

This is one of nine tenant-scoped Sentinel data connectors with an identical three-argument shape: a
name, a workspace, and an optional tenant. The module is small on purpose — the resource is — and its
value is in what the documentation says about the three things that are easy to get wrong: the
tenant argument that looks like a cross-tenant switch, the absence of any update path, and the fact
that a connector is the upstream on which a detection's ability to fire silently depends.

## In scope

- `azurerm_sentinel_data_connector_azure_advanced_threat_protection` — a single resource named `this`.

## Out of scope / consumed by id

- **The Log Analytics workspace and its Sentinel onboarding.** Separate modules; consumed by ID.
- **The detections built on this connector's data.** Analytics rules are separate resources, and the
  provider models no relationship between a rule and the connector feeding it — see *Provider
  gotchas*.
- **The product-side configuration.** Defender for Identity's sensors, on the domain controllers, are deployed and configured in Defender — not here.
- **Licensing and consent.** Defender for Identity requires its own licensing, typically through a Microsoft 365 E5 or equivalent plan.

## Consumes

| Input | Type | Source |
|---|---|---|
| `name` | `string` | caller — an ARM name, force-new |
| `log_analytics_workspace_id` | `string` | the Sentinel onboarding module → **`workspace_id`** |
| `tenant_id` | `string` | **omit it** — the computed default is the only workable value |

> ⚠️ **Take the workspace ID from the onboarding module's `workspace_id` output**, not from the
> workspace module's `id`: both carry the same value, but the former creates the dependency edge that
> makes Terraform onboard Sentinel before creating the connector.

## 🔑 Required Azure RBAC Roles / Permissions

| Operation | Role | Scope |
|---|---|---|
| Creating or deleting a data connector | **Microsoft Sentinel Contributor** | the resource group containing the Log Analytics workspace, or the workspace |
| Reading connectors | **Microsoft Sentinel Reader** | the same scope |

`Contributor` or `Owner` at the same scope also work, and are broader than needed.

> ⚠️ **Azure RBAC is only half of it.** Connecting a Microsoft 365 or Entra workload usually also
> requires tenant-level rights on the product side — a Global Administrator or Security Administrator in the tenant — which are not Azure roles and
> cannot be granted through this module.

## Azure Prerequisites

- The Log Analytics workspace **already onboarded to Microsoft Sentinel**.
- ****A Defender for Identity licence**, typically via Microsoft 365 E5 or an equivalent plan.**
- ****Defender for Identity already deployed and reporting** — sensors installed on the domain controllers. A connector in front of an unconfigured product delivers nothing.**
- **Workspace retention long enough to be useful for the data.** Sentinel has no storage of its own,
  so retention bounds both what a detection can look back at and what an analyst can investigate
  after the fact.

## Emits

| Output | Description | Kind |
|---|---|---|
| `id` | The Resource ID of the data connector | Passthrough |
| `name` | The connector's ARM name | Passthrough |
| `log_analytics_workspace_id` | The workspace this connector writes into | Passthrough |
| `tenant_id` | The tenant being collected from | Passthrough |
| `tenant_id_was_explicit` | Derived | Derived |
| `collects` | A constant naming what this connector brings into the workspace | Derived |
| `is_upstream_of_detections` | Always true, and emitted because it is the fact most easily forgotten: detections built on this connector's tables cannot fire without it | Constant |
| `every_argument_is_force_new` | Always true | Constant |
| `import_checks_the_connector_kind` | Always true, and an unusually protective import guard | Constant |
| `requires_the_workspace_to_be_sentinel_onboarded` | Always true, and enforced by nothing offline | Constant |
| `applies_are_not_serialised_by_the_provider` | Always true | Constant |
| `management_moves_to_the_defender_portal` | Always true - Sentinel's Azure portal experience retires 2027-03-31 and moves to the Microsoft Defender portal; the ARM resources are unaffected | Constant |

> No secret is accepted and none is emitted. None of the nine clone connectors takes a credential —
> authorisation is the service's, through the tenant the running account belongs to.

## Provider gotchas

- ⚠️ **`tenant_id` looks like a cross-tenant switch and is not.** The provider states that only the
  same tenant as the running account is allowed, because cross-tenant collection is not supported
  yet. It is optional and computed, so omitting it resolves to that same tenant — which is the only
  workable value.
- ⚠️ **Nothing is updatable.** All three arguments are force-new and the schema omits the `update`
  timeout, so declaring one fails at plan.
- 🔴 **So every change is a destroy-and-recreate, and for a connector that is a gap in
  collection.** Whatever would have been ingested between the destroy and the create is simply
  absent, and no detection built on the table will report it.
- ⚠️ **The API version is a preview one**, so expect this resource's argument surface to move more
  than a stable resource's would.
- ⚠️ **The provider models no relationship between a connector and the rules that depend on it.**
  Terraform cannot order them, and no output on either side reveals the dependency — which is why
  this module emits a constant `is_upstream_of_detections` rather than leaving it unsaid.
- **One connector of a given type per workspace** in normal use; a second is redundant rather than
  additive.
- **No `tags`.** Tag the workspace.
- **`lifecycle` is not valid inside a `module` block**, so a caller cannot add `prevent_destroy`.
- 📅 **Azure portal retirement - March 31, 2027.** Microsoft states that after that date Microsoft Sentinel
  will no longer be supported in the Azure portal and will be available only in the Microsoft Defender
  portal, with Azure portal users redirected there; since July 2025 many new customers are onboarded and
  redirected automatically. This changes the management experience, not the resources: these are ARM
  resources and Terraform talks to ARM, so what this module manages continues to exist and stays manageable
  from code. `management_moves_to_the_defender_portal` is emitted so the date reaches a plan.

## Design decisions

- Per this module suite's single-primary-resource convention, the resource is named `this`.
- **`tenant_id` defaults to `null` and the documentation recommends omitting it.** The computed
  default is the only value that can work, so an explicitly-set tenant adds a way to be wrong
  without adding a capability. `tenant_id_was_explicit` is emitted so a review can see which
  configurations took that risk.
- **The tenant restriction is documented, not enforced.** This module cannot see which tenant the
  running account belongs to, so a validation would either be wrong or would reject legal input. The
  GUID *shape* is checked; the restriction is stated.
- **`collects` is emitted as a constant string.** A Resource ID and an ARM name say nothing about
  what data a connector brings, and that is the question a coverage review actually asks — so the
  answer is in the outputs rather than only in this document.
- **`is_upstream_of_detections` is emitted as a constant `true`.** A constant output earns its place
  when the fact is important and otherwise invisible: destroying a connector breaks no rule's
  configuration and makes every rule built on its data permanently silent.
- **`log_analytics_workspace_id` is shape-validated and a bare GUID rejected**, because
  `azurerm_log_analytics_workspace` exports an attribute of the same name carrying the wrong value.
- **The nine clones share one generated shape deliberately.** They have the same schema, the same
  lifecycle and the same failure modes; differentiating their documentation beyond what actually
  differs would invent distinctions a reader would then have to check.
