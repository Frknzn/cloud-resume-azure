output "site_url" {
  value = azurerm_storage_account.site.primary_web_endpoint
}

output "api_url" {
  value = "https://${azurerm_function_app_flex_consumption.crc.default_hostname}/api/visitors"
}

output "github_client_id" {
  description = "Set as the AZURE_CLIENT_ID repository variable."
  value       = azurerm_user_assigned_identity.github.client_id
}
