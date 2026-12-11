mock_provider "azapi" {
  mock_resource "azapi_resource" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Insights/dataCollectionRules/mock"
    }
  }
  mock_data "azapi_client_config" {
    defaults = {
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
    }
  }
}

run "container_network_logs_enabled_adds_stream_and_dce" {
  command = apply

  module {
    source = "./modules/monitoring"
  }

  variables {
    aks_cluster_id                = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ContainerService/managedClusters/test-aks"
    enable_container_network_logs = true
    location                      = "eastus"
    log_analytics_workspace_id    = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-test"
    parent_id                     = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test"
    prometheus_workspace_id       = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Monitor/accounts/prom-test"
  }

  assert {
    condition = (
      contains(azapi_resource.dcr_msci.body.properties.dataSources.extensions[0].streams, "Microsoft-ContainerNetworkLogs") &&
      contains(azapi_resource.dcr_msci.body.properties.dataFlows[0].streams, "Microsoft-ContainerNetworkLogs")
    )
    error_message = "Enabling container network logs should include Microsoft-ContainerNetworkLogs in both the Container Insights extension and data flow streams."
  }

  assert {
    condition     = azapi_resource.dcr_msci.body.properties.dataCollectionEndpointId == azapi_resource.dce_msprom.id
    error_message = "Enabling container network logs should set the Container Insights DCR dataCollectionEndpointId to the monitoring module ingestion endpoint."
  }
}

run "container_network_logs_disabled_keeps_existing_streams" {
  command = apply

  module {
    source = "./modules/monitoring"
  }

  variables {
    aks_cluster_id             = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.ContainerService/managedClusters/test-aks"
    location                   = "eastus"
    log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-test"
    parent_id                  = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test"
    prometheus_workspace_id    = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Monitor/accounts/prom-test"
  }

  assert {
    condition = (
      !contains(azapi_resource.dcr_msci.body.properties.dataSources.extensions[0].streams, "Microsoft-ContainerNetworkLogs") &&
      !contains(azapi_resource.dcr_msci.body.properties.dataFlows[0].streams, "Microsoft-ContainerNetworkLogs")
    )
    error_message = "When container network logs are not enabled, the Container Insights DCR should keep the existing streams without Microsoft-ContainerNetworkLogs."
  }

  assert {
    condition     = try(azapi_resource.dcr_msci.body.properties.dataCollectionEndpointId, null) == null
    error_message = "When container network logs are not enabled, the Container Insights DCR should not set dataCollectionEndpointId."
  }
}
