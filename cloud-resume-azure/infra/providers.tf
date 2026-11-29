terraform {
  required_version = ">= 1.6"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.30, < 5.0"
    }
  }

  # Remote state. The backend storage account is bootstrapped once with the
  # Azure CLI (see infra/README.md) and lives outside the managed resource group.
  backend "azurerm" {
    resource_group_name  = "rg-crc-tfstate"
    storage_account_name = "sttfstatefurkan"
    container_name       = "tfstate"
    key                  = "cloud-resume.tfstate"
    use_azuread_auth     = true
  }
}

# Subscription is taken from ARM_SUBSCRIPTION_ID.
# Data-plane calls (static website settings) use account keys fetched via ARM.
# Cloud Shell's managed identity cannot issue per-account storage tokens, so
# storage_use_azuread is left off. The GitHub pipeline still uploads with Entra ID.
provider "azurerm" {
  features {}
}
