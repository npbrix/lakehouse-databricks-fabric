# 0012 – Data model: integrated silver, dimensional gold, owned by the domains

Status: Accepted

## Context
The sources deliver files per system. Reports need stable, easy-to-query models,
and each domain (Data Mesh) owns its data from source to data product.

## Decision
- Silver: integrated, entity-based model per domain (one table per business entity,
  close to 3NF). Load pattern per data type: master data upsert (SCD 1), events append,
  reference data full replacement. No business aggregates in silver.
- Gold: dimensional model (Kimball star schemas) per domain, with SCD 2 where history
  is required.
- Kimball and Data Mesh work together: each domain owns its star schemas as data products.
  Conformed dimensions used by several domains (date, security) are agreed across the
  domains through federated governance and published by the owning domain.

## Alternatives considered
- Only Kimball, no integrated silver: fewer layers, but every star schema repeats the
  cleaning and integration logic.
- Data Vault 2.0 in silver: strong for many sources and full auditability, but many more
  tables (hubs, links, satellites) than two domains with six entities need.
- One big table per use case: fast to build, but duplicated logic and no shared dimensions.

## Consequences
- Two models to maintain (silver and gold), each with one clear job.
- Conformed dimensions need an owner and an agreement process across domains.