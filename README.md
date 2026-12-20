# Lakehouse on Databricks and Microsoft Fabric

A hands-on lakehouse for a fictional wealth management company, built on Databricks with
Unity Catalog and served to Power BI through Microsoft Fabric. Design choices are documented
as Architecture Decision Records in [`docs/decisions/`](docs/decisions/).

> **Status:** work in progress. See the [roadmap](#roadmap).

## Architecture

```
Source systems ──> Landing volumes ──> Bronze ──> Silver ──> Gold ──> Fabric / Power BI
                    (one per system)   (source    (business  (data
                                        lineage)   entities)  products)
```

- Lakeflow Spark Declarative Pipelines in Python, one pipeline per domain from bronze to gold
- Metadata-driven ingestion with Auto Loader: one YAML file per source system, no new code per source
- Kimball star schema in gold, consumed by a Direct Lake semantic model in Fabric
- Declarative Automation Bundles for deployment, with dev and prod targets
- Synthetic source data with deliberate data quality issues and schema drift
- Runs on Databricks Free Edition (serverless)

## Design documents

Analysis and design come before code, as in a customer project.

| Document | Content |
|---|---|
| [Requirements](docs/requirements.md) | Business questions and KPIs the solution must answer |
| [Source analysis](docs/source-analysis.md) | Keys, delivery, deletes, late data and quality findings per source |
| [Silver data model](docs/data-model-silver.md) | Conceptual and logical model per domain |
| [Source-to-target mapping](docs/mapping-silver.md) | Column-level mapping from bronze to silver |
| [Rule catalog](sql/quality/) | Data quality rules with owner and severity, used by the pipelines |

## Unity Catalog design

Two business domains (Data Mesh), each with its own catalog per environment.

| Layer | Catalog | Schema | Table | Example |
|---|---|---|---|---|
| Bronze (source lineage) | domain | `bronze_<source_system>` | source dataset | `dev_wealth.bronze_core_banking.customers` |
| Silver (business model) | domain | `silver` | business entity | `dev_wealth.silver.customer` |
| Gold (data products) | domain | `gold` | data product | `dev_market.gold.prices` |

| Domain | Catalogs | Source systems |
|---|---|---|
| Wealth | `dev_wealth`, `prod_wealth` | `core_banking`, `legacy_accounts` |
| Market | `dev_market`, `prod_market` | `investment_system`, `business_reference`, `price_partner` |

## Design principles

- **One catalog per domain and environment** (`dev_wealth`, `prod_market`, ...): each domain owns its data and access rights (Data Mesh), and dev and prod are fully separated.
- **Bronze is organised by source system:** one schema per system (`bronze_core_banking`, `bronze_price_partner`, ...), each with its own `landing` volume, so you can always see where data comes from and grant access per source.
- **Silver and gold are organised by business meaning:** one `silver` and one `gold` schema per domain. Silver holds business entities, gold holds the domain's data products.
- **Only gold is shared across domains:** other teams get `SELECT` on the market domain's gold layer, never on bronze or silver, so consumers depend on curated, stable data products.
- **Everything as code:** Unity Catalog (catalogs, schemas, grants, tags) and service principals are managed by Terraform in infra/terraform/unity_catalog. Every change goes through terraform plan and apply, never the UI.
- **Adding a domain or a source system** means a few lines in the YAML file and a terraform apply, with no code changes.
- **Workloads**: pipelines and jobs are deployed with Databricks Asset Bundles (Declarative Automation Bundles) (databricks.yml, resources/).
- **Quality rules belong to the domain:** one rule table, `dq.rules`, per domain catalog.


## Getting started

```powershell
pip install -r requirements-dev.txt
pip install -e .
python -m pytest
terraform -chdir=infra/terraform/unity_catalog init
terraform -chdir=infra/terraform/unity_catalog workspace select dev
terraform -chdir=infra/terraform/unity_catalog apply -var-file=dev.tfvars
python scripts/generate_data.py --batch 1 --env dev --upload
databricks bundle deploy
databricks bundle run wealth_pipeline
```

## Roadmap

- [x] Project setup: bundles, Databricks Connect, tests
- [x] Unity Catalog design as code
- [x] Synthetic source data
- [x] Bronze: metadata-driven ingestion with Auto Loader
- [x] Schema evolution: from rescued data to a governed column
- [x] Unity Catalog, access model and grants with Terraform
- [ ] CI/CD: dev → test → prod with bundles, Terraform and approvals    *(in progress)*
- [ ] Ingestion patterns per source: Oracle CDC, watermark, snapshot diff, full load
- [ ] Ingestion operations: data quality framework, quarantine, replay, SLAs and cut-over
- [ ] Analysis and design: requirements, source analysis, silver data model, mapping and rule catalog    *(in progress)*
- [ ] Silver: cleansing and data quality rules from configuration
- [ ] Gold: Kimball, SCD2 and data products with data contracts and output ports
- [ ] Governance: classification tags, ABAC masking and lineage
- [ ] Cost control and reference architecture for workspaces and networking
- [ ] Microsoft Fabric: Direct Lake semantic model and Power BI report
- [ ] AI output port: gold data products as MCP tools for Claude
- [ ] Optional, on Azure: one workspace per environment, Data Factory, MCP on Container Apps

## Decisions

| ADR | Decision |
|---|---|
| [0001](docs/decisions/0001-synthetic-data.md) | Synthetic data with deliberate errors |
| [0002](docs/decisions/0002-bronze-schema-contract.md) | Bronze: explicit schema with rescued data |
| [0003](docs/decisions/0003-unity-catalog-naming.md) | Source systems in bronze, business meaning in silver and gold |
| [0004](docs/decisions/0004-terraform-for-the-platform.md) | Terraform for the platform, bundles for workloads |
| [0012](docs/decisions/0012-data-model-silver-and-gold.md) | Integrated silver, dimensional gold, owned by the domains |
| [0013](docs/decisions/0013-quality-rule-in-a-table.md) | Data quality rules in a Delta table, one per domain |