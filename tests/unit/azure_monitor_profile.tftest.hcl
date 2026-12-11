mock_provider "azapi" {
  mock_data "azapi_client_config" {
    defaults = {
      subscription_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000"
    }
  }
}
mock_provider "random" {}

variables {
  location  = "eastus"
  name      = "test-aks"
  parent_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test"
}

run "container_network_logs_use_preview_api_and_serialize" {
  command = plan

  variables {
    azure_monitor_profile = {
      container_insights = {
        enabled                             = true
        log_analytics_workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-test"
        container_network_logs              = "Enabled"
      }
    }
  }

  assert {
    condition     = azapi_resource.this.body.properties.azureMonitorProfile.containerInsights.containerNetworkLogs == "Enabled"
    error_message = "azureMonitorProfile.containerInsights.containerNetworkLogs should serialize the configured value."
  }

  assert {
    condition     = azapi_resource.this.type == "Microsoft.ContainerService/managedClusters@2026-03-02-preview"
    error_message = "Container network logs should use the preview API version that supports containerInsights.containerNetworkLogs."
  }

  assert {
    condition     = azapi_resource.this.body.properties.azureMonitorProfile.containerInsights.enabled == true && azapi_resource.this.body.properties.azureMonitorProfile.containerInsights.logAnalyticsWorkspaceResourceId == "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-test"
    error_message = "Container Insights settings should preserve enablement and workspace wiring when container network logs are configured."
  }
}

run "container_network_logs_omitted_uses_default_api" {
  command = plan

  variables {
    azure_monitor_profile = {
      metrics = {
        enabled = true
      }
    }
  }

  assert {
    condition     = azapi_resource.this.body.properties.azureMonitorProfile.containerInsights == null
    error_message = "azureMonitorProfile.containerInsights should remain unset when container_insights is not configured."
  }

  assert {
    condition     = azapi_resource.this.type == "Microsoft.ContainerService/managedClusters@2026-07-01"
    error_message = "The stable managed cluster API should remain the default when container network logs are not configured."
  }
}

run "invalid_container_network_logs_value_is_rejected" {
  command = plan

  variables {
    azure_monitor_profile = {
      container_insights = {
        container_network_logs              = "InvalidValue"
        enabled                             = true
        log_analytics_workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-test"
      }
    }
  }

  expect_failures = [
    var.azure_monitor_profile,
  ]
}

run "enabling_network_logs_requires_container_insights" {
  command = plan

  variables {
    azure_monitor_profile = {
      container_insights = {
        container_network_logs              = "Enabled"
        log_analytics_workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-test"
      }
    }
  }

  expect_failures = [var.azure_monitor_profile]
}

run "disabling_network_logs_requires_the_workspace" {
  command = plan

  variables {
    azure_monitor_profile = {
      container_insights = {
        container_network_logs = "Disabled"
        enabled                = true
      }
    }
  }

  expect_failures = [var.azure_monitor_profile]
}

run "reject_invalid_container_insights_workspace_id" {
  command = plan

  variables {
    azure_monitor_profile = {
      container_insights = {
        container_network_logs              = "Enabled"
        enabled                             = true
        log_analytics_workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.Monitor/accounts/prom-test"
      }
    }
  }

  expect_failures = [var.azure_monitor_profile]
}

run "disabling_network_logs_does_not_disable_container_insights" {
  command = plan

  variables {
    azure_monitor_profile = {
      container_insights = {
        container_network_logs              = "Disabled"
        enabled                             = true
        log_analytics_workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-test/providers/Microsoft.OperationalInsights/workspaces/law-test"
      }
    }
  }

  assert {
    condition     = azapi_resource.this.body.properties.azureMonitorProfile.containerInsights.containerNetworkLogs == "Disabled" && azapi_resource.this.body.properties.azureMonitorProfile.containerInsights.enabled
    error_message = "Disabling network log forwarding should keep Container Insights enabled."
  }
}

run "container_insights_without_network_logs_uses_preview_api" {
  command = plan

  variables {
    azure_monitor_profile = {
      container_insights = {
        enabled = false
      }
    }
  }

  assert {
    condition     = azapi_resource.this.type == "Microsoft.ContainerService/managedClusters@2026-03-02-preview"
    error_message = "Container Insights should use the preview API version that supports azureMonitorProfile.containerInsights."
  }

  assert {
    condition     = azapi_resource.this.body.properties.azureMonitorProfile.containerInsights.enabled == false
    error_message = "Container Insights should serialize explicit disabled state."
  }
}
