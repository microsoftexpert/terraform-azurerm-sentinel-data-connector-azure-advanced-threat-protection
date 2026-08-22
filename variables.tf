variable "name" {
  type        = string
  description = <<-EOT
    The name of the data connector in ARM. Required and force-new.

    Not shown to analysts anywhere — the Sentinel portal lists connectors by product, not by
    this name. So it is an identifier for your own benefit: something stable and descriptive beats a
    GUID, because it is the string you will see in plan output and Resource IDs.

    Force-new, like every argument on this resource — and on a connector a replacement is not a
    metadata edit. The old connector is deleted before the new one is created, so collection stops for
    the length of the apply, and nothing in the plan says so.

    THE IMPORTER CHECKS THE CONNECTOR KIND, WHICH IS UNUSUAL AND WORTH RELYING ON. Every data
    connector in this family shares one ID shape - `.../dataConnectors/<name>` - and nothing in that ID
    says which kind of connector it is. So an ID alone cannot tell you whether it belongs to this
    module or to one of its dozen-plus siblings. The provider closes that gap: its importer is bound to
    this connector's specific kind and verifies it before adopting the resource, so importing the wrong
    kind is refused rather than silently adopted into a module that will then plan a permanent diff.
  EOT

  validation {
    condition     = length(trimspace(var.name)) > 0
    error_message = "name must not be empty. That is the whole of the provider's check on this field - it applies StringIsNotEmpty and nothing else, so there is no pattern, no length bound and no character restriction to mirror."
  }

  validation {
    condition     = !startswith(lower(trimspace(var.name)), "/subscriptions/")
    error_message = "name is the connector's short ARM name, not a Resource ID. A value beginning with \"/subscriptions/\" is the whole connector ID; pass only its last segment. The provider would accept it - StringIsNotEmpty is satisfied by any non-empty string - and you would end up with a connector whose name is a Resource ID."
  }

  validation {
    condition     = var.name == trimspace(var.name)
    error_message = "name must not have leading or trailing whitespace. THE MODULE SENDS THIS VALUE UNMODIFIED: the non-empty check above judges the trimmed value, but main.tf passes exactly what you supplied, so a padded name would pass validation here and be refused by Azure. The provider's own check is StringIsNotEmpty, which a padded value satisfies."
  }
}

variable "log_analytics_workspace_id" {
  type        = string
  description = <<-EOT
    The Log Analytics workspace this connector writes into. Required and force-new.

    Wire this from the Sentinel onboarding module's `workspace_id` output rather than from the
    workspace module's `id`. Both carry the same value, but reading it through the onboarding module
    makes Terraform order onboarding before this connector — and a connector created against a
    workspace that has not been onboarded fails at apply.

    It takes the workspace's ARM Resource ID. Note that `azurerm_log_analytics_workspace` also
    exports an attribute literally named `workspace_id`, which is the customer/GUID identifier and is
    not what belongs here — a bare GUID is rejected at plan time.
  EOT

  validation {
    condition = can(regex(
      "(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft[.]OperationalInsights/workspaces/[^/]+$",
    var.log_analytics_workspace_id))
    error_message = "log_analytics_workspace_id must be a complete Log Analytics workspace Resource ID, e.g. \"/subscriptions/<sub>/resourceGroups/<rg>/providers/Microsoft.OperationalInsights/workspaces/<name>\". The check is anchored at BOTH ends: the connector's own ID extends this path with /providers/Microsoft.SecurityInsights/dataConnectors/<name> and must not be accepted here. Prefer the Sentinel onboarding module's `workspace_id` output; a bare GUID is the workspace's customer ID and is a different thing entirely."
  }

  validation {
    condition     = var.log_analytics_workspace_id == trimspace(var.log_analytics_workspace_id)
    error_message = "log_analytics_workspace_id must not have leading or trailing whitespace. The format check above judges the trimmed value while main.tf passes the value unmodified, so a resource ID copied out of a wrapped terminal would pass here and fail at apply."
  }
}

variable "tenant_id" {
  type        = string
  default     = null
  description = <<-EOT
    The tenant this connector collects from. Optional, computed, and force-new — and this module
    recommends omitting it.

    IT LOOKS LIKE A CROSS-TENANT SWITCH AND IS NOT. The provider states the restriction plainly:
    only the same tenant as the running account is allowed, because cross-tenant collection is not
    supported yet. So the only value that can work is your own tenant — which is exactly what the
    computed default resolves to.

    Consequences worth stating:
      * Omitting it is the recommended shape. The computed default is the only workable value, and an
        argument you never set cannot drift from it.
      * Setting another tenant's ID is accepted by the type system and fails at apply. This module
        validates the GUID *shape* and documents the restriction rather than pretending to check
        which tenant you are running as — which it cannot see.
      * It is force-new, so correcting a wrong value destroys and recreates the connector, which
        means a gap in collection (see the module's documentation).

    Set it explicitly only where a policy requires every argument to be stated, and then set it to
    your own tenant.
  EOT

  validation {
    condition     = var.tenant_id == null || can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", coalesce(var.tenant_id, "x")))
    error_message = "tenant_id must be a GUID when set. Omit the argument entirely to use the running account's tenant, which is the only tenant this connector can collect from."
  }
}

variable "timeouts" {
  type = object({
    create = optional(string)
    read   = optional(string)
    delete = optional(string)
  })
  default     = null
  description = <<-EOT
    Operation timeouts.

    There is no `update` timeout, because there is no update operation: all three arguments are
    force-new, and the provider's schema omits the field — writing `update` into the resource's own
    timeouts block fails at `terraform validate`.

    But note what happens if you pass one HERE. This variable's object type declares only three
    attributes, and Terraform's object conversion SILENTLY DISCARDS an `update` key rather than
    rejecting it. So a timeouts block copied from a sibling module that does have four fields applies
    three of them and says nothing about the fourth.
  EOT

  validation {
    condition = var.timeouts == null || alltrue([
      for d in [
        try(var.timeouts.create, null),
        try(var.timeouts.read, null),
        try(var.timeouts.delete, null),
      ] : d == null || can(regex("^[0-9]+([.][0-9]+)?[a-z]+([0-9]+([.][0-9]+)?[a-z]+)*$", d))
    ])
    error_message = "Each timeout must be an unsigned Go duration string built from number+unit pairs using the ASCII units ns, us, ms, s, m or h - for example \"30m\", \"90s\" or \"1h30m\". A bare number (\"30\") or a spelled-out unit (\"30 minutes\") is not a duration."
  }

  validation {
    condition = var.timeouts == null ? true : length([
      for v in [var.timeouts.create, var.timeouts.read, var.timeouts.delete] :
      v if v != null && can(regex("^0+(ns|us|ms|s|m|h)?$", trimspace(v)))
    ]) == 0
    error_message = "a timeout of zero aborts the operation immediately - it does not disable the limit and does not fall back to the provider default. A configured value overwrites the resource's declared timeout and the SDK returns it as-is, so the provider ends up calling context.WithTimeout with a zero duration. Omit the key instead. NOTE there are only three keys here: this resource has no update operation."
  }
}

# There is no `tags` variable. The provider exposes none on Sentinel data connectors — tag the
# Log Analytics workspace instead.
