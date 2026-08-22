output "id" {
  value       = azurerm_sentinel_data_connector_azure_advanced_threat_protection.this.id
  description = "The Resource ID of the data connector. Ends in `/dataConnectors/<name>` under the workspace."
}

output "name" {
  value       = azurerm_sentinel_data_connector_azure_advanced_threat_protection.this.name
  description = "The connector's ARM name. Force-new, and not shown to analysts — the portal lists connectors by product."
}

output "log_analytics_workspace_id" {
  value       = azurerm_sentinel_data_connector_azure_advanced_threat_protection.this.log_analytics_workspace_id
  description = "The workspace this connector writes into. Force-new."
}

output "tenant_id" {
  value       = azurerm_sentinel_data_connector_azure_advanced_threat_protection.this.tenant_id
  description = "The tenant being collected from. Computed when the input was omitted, which is the recommended shape — cross-tenant collection is not supported, so the running account's tenant is the only workable value."
}

output "tenant_id_was_explicit" {
  value       = var.tenant_id != null
  description = "Derived. Whether a tenant was stated in the configuration rather than left to the computed default. `true` is not wrong, but it is worth a look: the only value that can work is your own tenant, so an explicit value adds a way to be wrong without adding a capability."
}

output "collects" {
  value       = "Microsoft Defender for Identity alerts"
  description = "A constant naming what this connector brings into the workspace. Emitted because a Resource ID and an ARM name say nothing about the data, and the question a review actually asks about a connector is what it feeds."
}

output "is_upstream_of_detections" {
  value       = true
  description = "Always true, and emitted because it is the fact most easily forgotten: detections built on this connector's tables cannot fire without it. A destroy here does not break any alert rule's configuration — it just makes those rules permanently silent, which looks identical to a quiet period."
}

# --- Facts verified in the provider source, consequential and inferable from nothing else -----------

output "every_argument_is_force_new" {
  value       = true
  description = "Always true. The resource declares no Update function at all - only Create, Read and Delete - so there is no in-place change of any kind. Renaming the connector, repointing it at another workspace, or correcting the tenant or subscription all destroy and recreate it. For a data connector that is not a metadata edit: collection stops when the old one is deleted and resumes when the new one is created, and the ingestion gap in between is invisible in the plan."
}

output "import_checks_the_connector_kind" {
  value       = true
  description = "Always true, and an unusually protective import guard. The provider's importer is bound to this connector's specific kind and verifies it before adopting the resource, so importing a data connector of a DIFFERENT kind into this module is refused rather than silently adopted. Every data connector in the family shares one ID shape - .../dataConnectors/<name> - with nothing in the ID naming the kind, so without that check a mistyped import would bind the wrong resource type to the wrong module and produce a permanent diff."
}

output "requires_the_workspace_to_be_sentinel_onboarded" {
  value       = true
  description = "Always true, and enforced by nothing offline. A data connector can only be created on a Log Analytics workspace that Sentinel has been onboarded onto; the provider does not check it and neither can this module. Wire `log_analytics_workspace_id` from the Sentinel onboarding module's own output rather than from the workspace module, so Terraform orders onboarding first - passing the workspace ID directly type-checks, plans cleanly, and fails at apply."
}

output "applies_are_not_serialised_by_the_provider" {
  value       = true
  description = "Always true. The provider takes no lock around data-connector writes, so several connectors on the same workspace apply concurrently. That is usually what you want, but it means the pre-create existence check and the create itself are not atomic: two configurations racing to create the same connector name on one workspace can both pass the check. Terraform will not do that to itself within one state, so this matters only when two separate configurations or pipelines target the same workspace."
}

# --- Service lifecycle -----------------------------------------------------------------------------

output "management_moves_to_the_defender_portal" {
  value       = true
  description = "Always true, and a transition-planning fact rather than a Terraform one. Microsoft states that after March 31, 2027 Microsoft Sentinel will no longer be supported in the Azure portal and will be available only in the Microsoft Defender portal, and that customers using Microsoft Sentinel in the Azure portal will be redirected to the Defender portal; since July 2025 many new customers are onboarded and redirected there automatically. This changes the management EXPERIENCE, not the resources: azurerm_sentinel_* are ARM resources and Terraform talks to ARM rather than to a portal, so the resources this module manages continue to exist and stay manageable from code. What does change is everything that assumes the Azure portal - runbooks, screenshots, analyst training, and any procedure that ends in a human clicking through Sentinel in the Azure portal. Emitted as a constant because the date is invisible in state, is inferable from nothing else this module emits, and needs planning long before it arrives."
}
