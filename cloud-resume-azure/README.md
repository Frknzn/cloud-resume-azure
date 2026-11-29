# Cloud Resume Challenge — Azure

My resume as a serverless web app on Azure, built end to end with CI/CD and Infrastructure as Code.

**Live site:** https://stcrcfurkan.z1.web.core.windows.net · **Status:** 🚧 in progress (target: 2026-12-06)

## Architecture

```
Browser ──► Azure Storage static website ($web: HTML/CSS/JS)
   │
   └─ fetch visitor count ──► Azure Function (Python, Flex Consumption)
                                   │
                                   └──► Azure Cosmos DB for NoSQL (free tier)

GitHub ──► GitHub Actions (test → deploy, OIDC) ──► Azure
Terraform (infra/) ──► all Azure resources
```

_TODO: replace with a proper diagram (docs/architecture.png)._

## Repository layout

| Folder | Contents |
|---|---|
| `frontend/` | Static resume site (HTML, CSS, vanilla JS) |
| `api/` | Visitor counter Azure Function (Python) + tests |
| `infra/` | Terraform configuration for all Azure resources |
| `docs/` | Diagrams and notes |

## Key decisions

| Decision | Choice | Why |
|---|---|---|
| Hosting | Azure Storage static website | Works within Azure for Students region limits; near-zero cost, built-in HTTPS on the web endpoint |
| API | Separate Function App on Flex Consumption | Linux Consumption is legacy for new apps; separate app = explicit CORS & config |
| Database | Cosmos DB for NoSQL, free tier | One free-tier account per subscription; throughput capped at DB level |
| IaC | Terraform (azurerm v4, remote state in Azure Storage) | Whole stack was destroyed and rebuilt from `infra/`; state lives outside the managed resource group |
| CI/CD auth | GitHub OIDC → user-assigned managed identity | No secrets in GitHub; identity scoped to the Function App and the site's storage only |

## Cost

_TODO: monthly cost estimate + budget alert screenshot._

## What I learned

_TODO_

## Roadmap

- [x] Phase 1 — Repo, budget alert, static resume
- [x] Phase 2 — Static site live on Azure Storage
- [x] Phase 3 — Cosmos DB + visitor counter Function
- [x] Phase 4 — Tests + CI/CD with OIDC
- [x] Phase 5 — Terraform: rebuild everything from code
- [ ] Phase 6 — Docs, diagram, cleanup, v1.0
