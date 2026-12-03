# 0004 – Terraform for the platform, bundles for workloads

Status: Accepted

## Context
Unity Catalog was created by a Python script that ran SQL. It could create objects but
not detect or remove changes made by hand, and it was a second tool next to bundles.

## Decision
Every object has exactly one owner: the tool that creates it also manages it.
Three layers, each with its own tool, team and pace of change:

1. Platform -> Terraform (databricks/databricks provider). Owned by the platform team,
   changes rarely. Workspaces, networking, metastore, catalogs, schemas, volumes, grants,
   groups, service principals, cluster policies and the tags on these objects.
   The Unity Catalog design is read from config/unity_catalog.yml.
2. Workloads -> Declarative Automation Bundles (YAML, deployed with the Databricks CLI).
   Owned by data engineers, changes often. Pipelines, jobs, apps and dashboards.
3. Tables -> the code inside the pipelines (Python/SQL). Tables, their properties and
   their table and column tags are created where the table is defined.

Grants use databricks_grants (authoritative), so grants made outside Terraform are removed
on the next apply. Tags in Terraform are additive: Terraform only manages the tags it
created (governed tags, later session, stop unknown tag keys). One state per environment.

## Alternatives considered
- Keep the Python script (or the Databricks SDK/CLI): simple, but no plan before a change
  and no drift detection.
- Bundles for schemas too: bundles can create schemas and volumes, which keeps one tool for
  small projects. Catalogs and workspaces still need another tool. Rejected because
  catalogs, grants and workspace infrastructure belong to the platform team, with a
  different lifecycle than the pipelines.
- Clicking in the UI: fine for a proof of concept, but not reproducible, not reviewed
  and impossible to keep identical across dev, test and prod.

## Consequences
Existing objects were imported, not recreated. Databricks sets some attributes itself
(storage_root, properties), so Terraform ignores them with lifecycle ignore_changes.
State starts local (one Terraform workspace per environment) and moves to HCP Terraform
(free plan, local execution) later session, so CI/CD can use it. At an Azure customer
state is remote with locking (e.g. Azure Storage), and apply only runs from CI/CD with a
service principal.