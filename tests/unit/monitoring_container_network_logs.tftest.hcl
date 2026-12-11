mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = {
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
    }
  }
}

mock_provider "random" {}

run "container_network_logs_enabled_adds_stream_and_dce" {
  command = apply

  module {
    source = "./modules/monitoring"
  }

  override_resource {
    target = azapi_resource.dce_msprom
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Insights/dataCollectionEndpoints/dce-msprom-mock"
    }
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
      tolist(azapi_resource.dcr_msci.body.properties.dataSources.extensions[0].streams) == tolist([
        "Microsoft-ContainerLog",
        "Microsoft-ContainerLogV2",
        "Microsoft-KubeEvents",
        "Microsoft-KubePodInventory",
        "Microsoft-ContainerNetworkLogs"
      ]) &&
      tolist(azapi_resource.dcr_msci.body.properties.dataFlows[0].streams) == tolist([
        "Microsoft-ContainerLog",
        "Microsoft-ContainerLogV2",
        "Microsoft-KubeEvents",
        "Microsoft-KubePodInventory",
        "Microsoft-ContainerNetworkLogs"
      ])
    )
    error_message = "Enabling container network logs should append Microsoft-ContainerNetworkLogs to both the Container Insights extension and data flow streams."
  }

  assert {
    condition     = azapi_resource.dcr_msci.body.properties.dataCollectionEndpointId == "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Insights/dataCollectionEndpoints/dce-msprom-mock"
    error_message = "Enabling container network logs should set the Container Insights DCR dataCollectionEndpointId to dce_msprom."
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
      tolist(azapi_resource.dcr_msci.body.properties.dataSources.extensions[0].streams) == tolist([
        "Microsoft-ContainerLog",
        "Microsoft-ContainerLogV2",
        "Microsoft-KubeEvents",
        "Microsoft-KubePodInventory"
      ]) &&
      tolist(azapi_resource.dcr_msci.body.properties.dataFlows[0].streams) == tolist([
        "Microsoft-ContainerLog",
        "Microsoft-ContainerLogV2",
        "Microsoft-KubeEvents",
        "Microsoft-KubePodInventory"
      ])
    )
    error_message = "When container network logs are not enabled, the Container Insights DCR should keep the baseline streams unchanged."
  }

  assert {
    condition     = try(azapi_resource.dcr_msci.body.properties.dataCollectionEndpointId, null) == null
    error_message = "When container network logs are not enabled, the Container Insights DCR should not set dataCollectionEndpointId."
  }
}

run "root_onboard_monitoring_with_container_insights_network_logs_enabled" {
  command = plan

  variables {
    azure_monitor_profile = {
      container_insights = {
        container_network_logs              = "Enabled"
        enabled                             = true
        log_analytics_workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-ci"
      }
      metrics = {
        enabled = true
      }
    }
    location                = "eastus"
    name                    = "test-aks"
    onboard_monitoring      = true
    parent_id               = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test"
    prometheus_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Monitor/accounts/prom-test"
  }

  assert {
    condition     = local.monitoring_enable_container_network_logs == true
    error_message = "Root monitoring wiring should pass enable_container_network_logs = true when container_network_logs is Enabled."
  }

  assert {
    condition     = local.monitoring_log_analytics_workspace_id == "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-ci"
    error_message = "Root monitoring wiring should fall back to azure_monitor_profile.container_insights.log_analytics_workspace_resource_id when addon_profile_oms_agent is omitted."
  }

  assert {
    condition     = module.monitoring[0].data_collection_endpoint_name == "MSProm-eastus-test-aks"
    error_message = "Root monitoring onboarding should succeed using azure_monitor_profile.container_insights.log_analytics_workspace_resource_id without addon_profile_oms_agent."
  }

  assert {
    condition     = azapi_resource.this.body.properties.azureMonitorProfile.containerInsights.containerNetworkLogs == "Enabled"
    error_message = "Root cluster payload should serialize containerNetworkLogs = Enabled alongside onboard_monitoring = true."
  }
}

run "root_onboard_monitoring_with_container_insights_network_logs_disabled" {
  command = plan

  variables {
    azure_monitor_profile = {
      container_insights = {
        container_network_logs              = "Disabled"
        enabled                             = true
        log_analytics_workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-ci"
      }
      metrics = {
        enabled = true
      }
    }
    location                = "eastus"
    name                    = "test-aks"
    onboard_monitoring      = true
    parent_id               = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test"
    prometheus_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Monitor/accounts/prom-test"
  }

  assert {
    condition     = local.monitoring_enable_container_network_logs == false
    error_message = "Root monitoring wiring should pass enable_container_network_logs = false when container_network_logs is Disabled."
  }

  assert {
    condition     = local.monitoring_log_analytics_workspace_id == "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-ci"
    error_message = "Root monitoring wiring should use azure_monitor_profile.container_insights.log_analytics_workspace_resource_id when addon_profile_oms_agent is omitted."
  }

  assert {
    condition     = module.monitoring[0].data_collection_endpoint_name == "MSProm-eastus-test-aks"
    error_message = "Root monitoring onboarding should succeed when container_network_logs is Disabled."
  }
}

run "root_onboard_monitoring_with_legacy_oms_addon_preserves_existing_behavior" {
  command = plan

  variables {
    addon_profile_oms_agent = {
      config = {
        log_analytics_workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-oms"
      }
      enabled = true
    }
    azure_monitor_profile = {
      container_insights = {
        enabled                             = false
        log_analytics_workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-ci"
      }
    }
    location                = "eastus"
    name                    = "test-aks"
    onboard_monitoring      = true
    parent_id               = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test"
    prometheus_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Monitor/accounts/prom-test"
  }

  assert {
    condition     = local.monitoring_enable_container_network_logs == false
    error_message = "Legacy addon_profile_oms_agent onboarding should keep enable_container_network_logs = false."
  }

  assert {
    condition     = local.monitoring_log_analytics_workspace_id == "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-oms"
    error_message = "Existing addon_profile_oms_agent workspace ID should keep precedence over azure_monitor_profile.container_insights."
  }

  assert {
    condition     = module.monitoring[0].data_collection_endpoint_name == "MSProm-eastus-test-aks"
    error_message = "Legacy addon_profile_oms_agent onboarding should continue to plan cleanly."
  }
}

run "root_onboard_monitoring_requires_workspace_id" {
  command = plan

  variables {
    location                = "eastus"
    name                    = "test-aks"
    onboard_monitoring      = true
    parent_id               = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test"
    prometheus_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Monitor/accounts/prom-test"
  }

  expect_failures = [
    var.onboard_monitoring,
  ]
}

run "root_onboard_monitoring_rejects_disabled_container_insights_workspace" {
  command = plan

  variables {
    azure_monitor_profile = {
      container_insights = {
        enabled                             = false
        log_analytics_workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-ci"
      }
    }
    location                = "eastus"
    name                    = "test-aks"
    onboard_monitoring      = true
    parent_id               = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test"
    prometheus_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Monitor/accounts/prom-test"
  }

  expect_failures = [
    var.onboard_monitoring,
  ]
}
