locals {
  aks_cluster_name                           = basename(var.aks_cluster_id)
  container_insights_base_streams            = ["Microsoft-ContainerLog", "Microsoft-ContainerLogV2", "Microsoft-KubeEvents", "Microsoft-KubePodInventory"]
  container_insights_streams                 = var.enable_container_network_logs ? concat(local.container_insights_base_streams, ["Microsoft-ContainerNetworkLogs"]) : local.container_insights_base_streams
  msprom_data_collection_legacy_name         = "MSProm-${var.location}-${local.aks_cluster_name}"
  msprom_data_collection_name                = length(local.msprom_data_collection_legacy_name) <= 44 ? local.msprom_data_collection_legacy_name : local.msprom_data_collection_truncated_name
  msprom_data_collection_name_prefix         = "MSProm-${var.location}-"
  msprom_data_collection_truncated_name      = "${local.msprom_data_collection_name_prefix}${local.msprom_data_collection_truncated_name_part}-${local.name_hash}"
  msprom_data_collection_truncated_name_part = trimsuffix(substr(local.aks_cluster_name, 0, max(1, 44 - length(local.msprom_data_collection_name_prefix) - 1 - length(local.name_hash))), "-")
  name_hash                                  = substr(sha1(local.aks_cluster_name), 0, 8)
}
