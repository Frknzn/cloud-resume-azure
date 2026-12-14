# Cloud Resume Challenge — Azure

My resume as a serverless web app on Azure: static site, visitor counter API, database, CI/CD and Infrastructure as Code, built end to end.

**Live site:** https://stcrcfurkan.z1.web.core.windows.net · **Status:** ✅ complete (Nov 2026)

## Architecture

```mermaid
flowchart LR
    user([Visitor]) --> site["Azure Storage<br/>static website ($web)"]
    site -- "POST /api/visitors" --> func["Azure Function<br/>Python 3.12 · Flex Consumption"]
    func -- "atomic incr (patch)" --> cosmos[("Cosmos DB for NoSQL<br/>free tier")]
    func -. logs .-> appi["Application Insights<br/>+ Log Analytics"]

    dev([git push]) --> gha["GitHub Actions"]
    gha -- "1. pytest" --> gha
    gha -- "2. OIDC login<br/>(managed identity)" --> func
    gha -- "3. upload site" --> site
    gha -- "4. smoke test" --> site

    tf["Terraform<br/>cloud-resume-azure/infra/"] -. provisions .-> site & func & cosmos & appi
```

All resources live in one resource group in Sweden Central. Terraform state is kept in a separate storage account so the whole stack can be destroyed and rebuilt.

## Repository layout

| Folder | Contents |
|---|---|
| `cloud-resume-azure/frontend/` | Resume site in English and Turkish (HTML, CSS, vanilla JS) |
| `cloud-resume-azure/api/` | Visitor counter Azure Function (Python) and unit tests |
| `cloud-resume-azure/infra/` | Terraform for every Azure resource, plus the state bootstrap steps |
| `.github/workflows/` | CI/CD pipeline |

## How it works

- **Counter:** the Function increments the count with a Cosmos DB patch `incr` operation, so concurrent visits never lose an update. The document is created on the first request; a race on that first create (HTTP 409) falls back to the increment.
- **Errors:** failures are logged to Application Insights and the client gets a generic `503`; no internal details leak.
- **Pipeline:** every push and pull request runs the tests. Pushes to `main` then log in to Azure with OIDC, deploy the Function, upload the site and run a smoke test against both.

## Key decisions

| Decision | Choice | Why |
|---|---|---|
| Hosting | Azure Storage static website | Static Web Apps is not available in the regions this subscription allows; Storage costs almost nothing |
| Region | Sweden Central | The only allowed region that supports every service used here |
| API | Function App on Flex Consumption | Linux Consumption is legacy for new apps; capped at 40 instances and 512 MB to limit cost |
| Database | Cosmos DB for NoSQL, free tier | Account-level throughput capped at 1000 RU/s so it can never bill for throughput |
| IaC | Terraform (azurerm v4, remote state) | Whole stack was destroyed and rebuilt from `cloud-resume-azure/infra/` |
| CI/CD auth | GitHub OIDC → user-assigned managed identity | No secrets in GitHub; the identity can only deploy to this Function App and write to the site's storage |

## Cost

Designed to stay inside free allowances: Cosmos DB free tier with a hard throughput cap, Flex Consumption's monthly free grant, a few MB of blob storage, and a 0.5 GB/day cap on Log Analytics. A subscription-level budget alert (200 TRY/month) watches for surprises.

## What I learned

- **Regional policy shapes architecture.** The student subscription only allows five regions, none of which host Static Web Apps. I moved hosting to Storage static websites and checked Functions and Cosmos DB availability per region before choosing Sweden Central.
- **The portal is not the source of truth.** The portal offered only preview regions for Cosmos DB, yet the CLI created the account in Sweden Central without issue.
- **OIDC subjects changed format.** GitHub now sends `repo:owner@id/repo@id:ref:...` instead of `repo:owner/repo:ref:...`. Login failed with `AADSTS700213` until the federated credential matched the new subject exactly.
- **Least privilege bites back, usefully.** The smoke test failed because the deploy identity could not read the storage account's settings. I hard-coded the site URL instead of granting a broader role.
- **Rebuilding from scratch surfaces real problems.** The Terraform rebuild hit a Cloud Shell token limitation for storage data-plane calls, a provider bug with values unknown at plan time, and drift on a setting the platform manages itself. Each one is fixed in `cloud-resume-azure/infra/` with a comment explaining why.

## Run it yourself

1. Bootstrap the state backend and apply the stack: see [`cloud-resume-azure/infra/README.md`](cloud-resume-azure/infra/README.md).
2. Set the `AZURE_CLIENT_ID`, `AZURE_TENANT_ID` and `AZURE_SUBSCRIPTION_ID` repository variables (the client ID is the `github_client_id` Terraform output).
3. Push to `main` or run the workflow manually.

Run the tests locally:

```bash
cd cloud-resume-azure/api
pip install -r requirements-dev.txt
python -m pytest
```
