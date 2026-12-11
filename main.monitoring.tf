# Monitoring module - conditionally instantiated
module "monitoring" {
  source = "./modules/monitoring"
  count  = var.onboard_monitoring ? 1 : 0

  aks_cluster_id             = local.aks_cluster_id
  location                   = var.location
  log_analytics_workspace_id = var.addon_profile_oms_agent.config.log_analytics_workspace_resource_id
  parent_id                  = var.parent_id
  prometheus_workspace_id    = var.prometheus_workspace_id
  enable_container_network_logs = try(
    var.azure_monitor_profile.container_insights.container_network_logs,
    null
  ) == "Enabled"
  retry    = var.retry
  tags     = var.tags
  timeouts = local.effective_timeouts

  # `aks_cluster_id` is a constructed string, so order these behind the cluster explicitly.
  depends_on = [azapi_resource.this]
}

# Alerting module - conditionally instantiated
module "alerting" {
  source = "./modules/alerting"
  count  = var.onboard_alerts ? 1 : 0

  aks_cluster_id = local.aks_cluster_id
  alert_email    = var.alert_email
  location       = var.location
  parent_id      = var.parent_id
  retry          = var.retry
  tags           = var.tags
  timeouts       = local.effective_timeouts

  depends_on = [azapi_resource.this]
}
