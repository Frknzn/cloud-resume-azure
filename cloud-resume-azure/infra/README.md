# Infrastructure (Terraform)

Everything except the Terraform state backend is created from this folder.

## One-time bootstrap (state backend)

```bash
az group create -n rg-crc-tfstate -l swedencentral
az storage account create -n sttfstatefurkan -g rg-crc-tfstate -l swedencentral \
  --sku Standard_LRS --min-tls-version TLS1_2 --allow-blob-public-access false
az storage container create -n tfstate --account-name sttfstatefurkan --auth-mode login
az role assignment create --assignee "$(az ad signed-in-user show --query id -o tsv)" \
  --role "Storage Blob Data Contributor" \
  --scope "$(az storage account show -n sttfstatefurkan -g rg-crc-tfstate --query id -o tsv)"
```

## Apply

```bash
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
terraform init
terraform plan -out tfplan
terraform apply tfplan
```

After apply: set `AZURE_CLIENT_ID` in GitHub to the `github_client_id` output and run the CI/CD workflow to deploy code.
