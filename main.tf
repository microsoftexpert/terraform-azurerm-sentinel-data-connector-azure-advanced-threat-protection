# Connects Microsoft Defender for Identity (the product the resource still calls Azure Advanced Threat Protection) to Microsoft Sentinel.
#
# One of nine tenant-scoped Sentinel data connectors that share an identical shape: a name, a
# workspace, and an optional tenant. Nothing is updatable, so every change is a destroy-and-recreate
# — and for a connector that means a gap in collection rather than a metadata edit.
resource "azurerm_sentinel_data_connector_azure_advanced_threat_protection" "this" {
  name                       = var.name
  log_analytics_workspace_id = var.log_analytics_workspace_id

  # Optional and computed. Omitting it takes the running account's tenant, which is the only tenant
  # this connector can collect from. See variables.tf.
  tenant_id = var.tenant_id

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]

    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
