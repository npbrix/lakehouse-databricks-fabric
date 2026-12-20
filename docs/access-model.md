# Access model

Grants are always given to groups, never to individual users.
All grants are managed by Terraform (infra/terraform/unity_catalog).

| Persona | Group | dev | test | prod |
|---|---|---|---|---|
| Platform admins | platform_admins | Owner of all catalogs | Owner | Owner |
| Domain data engineers | domain<domain>_engineers | ALL PRIVILEGES on own domain | SELECT on own domain | SELECT on own domain |
| Analysts | analysts | SELECT on gold | SELECT on gold | SELECT on gold |
| CI/CD | sp_cicd_<env> (service principal) | Deploys bundles and Terraform | Deploys | Deploys |
| Fabric / Power BI | sp_fabric (service principal) | - | - | SELECT on gold output ports |
| Everyone (implemented in Free Edition) | account users | SELECT on market gold | SELECT on market gold | SELECT on market gold |
| Pipelines | sp_pipelines_<domain>domain (service principal) | Writes to its own domain only | Same | Same |

Free Edition has no account console, so groups cannot be created there, but
workspace-level service principals can (sp_cicd and sp_pipelines_<domain>domain, created by Terraform).

## Identity source: Microsoft Entra ID

At a customer, people and groups are not created in Databricks. They come from
the company's Microsoft Entra ID, which is the single source of truth:

1. IT creates the groups in Entra ID (e.g. grp_market_engineers, grp_analysts)
   and manages who is a member. Joiners and leavers are handled there.
2. Databricks syncs them with automatic identity management (AIM). It is on by
   default for Azure Databricks accounts created after August 2025; older accounts
   enable it in the account console (Security -> User provisioning). The older
   alternative is SCIM provisioning via an enterprise app in Entra ID.
   Use one method, not both.
3. Synced groups are account-level ("External") groups. They are not created or
   changed by Terraform; Terraform only grants Unity Catalog privileges to them by name.

So the split is: Entra ID owns who is in a group, Terraform owns what the group may do.
Free Edition has no Entra ID integration, so `account users` stands in for these groups.