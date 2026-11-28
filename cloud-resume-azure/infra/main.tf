resource "azurerm_resource_group" "crc" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}

# ---------------------------------------------------------------- Static site
resource "azurerm_storage_account" "site" {
  name                            = "stcrc${var.name_suffix}"
  resource_group_name             = azurerm_resource_group.crc.name
  location                        = azurerm_resource_group.crc.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = var.tags
}

resource "azurerm_storage_account_static_website" "site" {
  storage_account_id = azurerm_storage_account.site.id
  index_document     = "index.html"
  error_404_document = "index.html"
}

# ---------------------------------------------------------------- Cosmos DB
resource "azurerm_cosmosdb_account" "crc" {
  name                = "cosmos-crc-${var.name_suffix}"
  resource_group_name = azurerm_resource_group.crc.name
  location            = azurerm_resource_group.crc.location
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"
  free_tier_enabled   = true
  minimal_tls_version = "Tls12"
  tags                = var.tags

  consistency_policy {
    consistency_level = "Session"
  }

  geo_location {
    location          = azurerm_resource_group.crc.location
    failover_priority = 0
    zone_redundant    = false
  }

  # Hard cap at the free-tier allowance so the account can never bill for throughput.
  capacity {
    total_throughput_limit = 1000
  }
}

resource "azurerm_cosmosdb_sql_database" "crc" {
  name                = "crc"
  resource_group_name = azurerm_resource_group.crc.name
  account_name        = azurerm_cosmosdb_account.crc.name
  throughput          = 400
}

resource "azurerm_cosmosdb_sql_container" "counter" {
  name                = "counter"
  resource_group_name = azurerm_resource_group.crc.name
  account_name        = azurerm_cosmosdb_account.crc.name
  database_name       = azurerm_cosmosdb_sql_database.crc.name
  partition_key_paths = ["/id"]
}

# ---------------------------------------------------------------- Monitoring
resource "azurerm_log_analytics_workspace" "crc" {
  name                = "log-crc-${var.name_suffix}"
  resource_group_name = azurerm_resource_group.crc.name
  location            = azurerm_resource_group.crc.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  daily_quota_gb      = 0.5
  tags                = var.tags
}

resource "azurerm_application_insights" "crc" {
  name                = "appi-crc-${var.name_suffix}"
  resource_group_name = azurerm_resource_group.crc.name
  location            = azurerm_resource_group.crc.location
  workspace_id        = azurerm_log_analytics_workspace.crc.id
  application_type    = "web"
  tags                = var.tags
}

# ---------------------------------------------------------------- Function App
resource "azurerm_storage_account" "func" {
  name                            = "stcrcfunc${var.name_suffix}"
  resource_group_name             = azurerm_resource_group.crc.name
  location                        = azurerm_resource_group.crc.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = var.tags
}

resource "azurerm_storage_container" "func_package" {
  name                  = "app-package"
  storage_account_id    = azurerm_storage_account.func.id
  container_access_type = "private"
}

resource "azurerm_service_plan" "func" {
  name                = "asp-crc-${var.name_suffix}"
  resource_group_name = azurerm_resource_group.crc.name
  location            = azurerm_resource_group.crc.location
  os_type             = "Linux"
  sku_name            = "FC1"
  tags                = var.tags
}

resource "azurerm_function_app_flex_consumption" "crc" {
  name                = "func-crc-${var.name_suffix}"
  resource_group_name = azurerm_resource_group.crc.name
  location            = azurerm_resource_group.crc.location
  service_plan_id     = azurerm_service_plan.func.id
  https_only          = true
  tags                = var.tags

  storage_container_type      = "blobContainer"
  storage_container_endpoint  = "${azurerm_storage_account.func.primary_blob_endpoint}${azurerm_storage_container.func_package.name}"
  storage_authentication_type = "StorageAccountConnectionString"
  storage_access_key          = azurerm_storage_account.func.primary_access_key

  runtime_name           = "python"
  runtime_version        = "3.12"
  maximum_instance_count = 40
  instance_memory_in_mb  = 512

  app_settings = {
    AzureWebJobsStorage = azurerm_storage_account.func.primary_connection_string
    COSMOS_CONNECTION   = azurerm_cosmosdb_account.crc.primary_sql_connection_string
    COSMOS_DB           = azurerm_cosmosdb_sql_database.crc.name
    COSMOS_CONTAINER    = azurerm_cosmosdb_sql_container.counter.name
  }

  site_config {
    application_insights_connection_string = azurerm_application_insights.crc.connection_string

    cors {
      allowed_origins = [trimsuffix(azurerm_storage_account.site.primary_web_endpoint, "/")]
    }
  }
}

# ---------------------------------------------------------------- GitHub Actions identity (OIDC)
resource "azurerm_user_assigned_identity" "github" {
  name                = "id-crc-github"
  resource_group_name = azurerm_resource_group.crc.name
  location            = azurerm_resource_group.crc.location
  tags                = var.tags
}

resource "azurerm_federated_identity_credential" "github_main" {
  name                = "github-main"
  resource_group_name = azurerm_resource_group.crc.name
  parent_id           = azurerm_user_assigned_identity.github.id
  issuer              = "https://token.actions.githubusercontent.com"
  subject             = var.github_oidc_subject
  audience            = ["api://AzureADTokenExchange"]
}

# Least privilege: deploy code to this Function App and write blobs to the site account only.
resource "azurerm_role_assignment" "github_func" {
  scope                = azurerm_function_app_flex_consumption.crc.id
  role_definition_name = "Website Contributor"
  principal_id         = azurerm_user_assigned_identity.github.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "github_site" {
  scope                = azurerm_storage_account.site.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.github.principal_id
  principal_type       = "ServicePrincipal"
}
