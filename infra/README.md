# edu-platform infrastructure

Terraform for the educational app, built step by step in `eu-north-1`.
Each task lands on its own branch and is merged into `main` through a PR.

| Task | What | Files |
|---|---|---|
| 1 | Terraform project, AWS provider, profile `edu-platform` | `versions.tf`, `variables.tf`, `main.tf`, `outputs.tf` |
| 2 | VPC across 3 AZs: 3 public + 3 private subnets, no NAT gateway | `vpc.tf` |
| 3 | RDS for PostgreSQL 17 on free-tier db.t4g.micro, 20 GB, test settings | `rds.tf` |
| 4 | Database in a public subnet, publicly accessible, port 5432 open only to `db_allowed_cidrs` | `rds.tf`, `terraform.tfvars` |
| 5 | IAM database authentication on, `rds-db:connect` policy for IAM user `terraform` as DB user `edu_iam_user` | `rds.tf`, `iam_db_auth.tf` |
| 6 | `edu_iam_user` login (member of `rds_iam`) via the PostgreSQL provider; local `psql` connects with an IAM token | `postgres.tf`, `../scripts/connect-db.ps1` |
| 7 | `app` schema (PostgreSQL provider) and `app.users` table (SQL run by Terraform as `edu_iam_user` with an IAM token) | `postgres.tf`, `../sql/001_create_users.sql`, `../scripts/run-sql.ps1` |

Note for step 7: the `cyrilgdn/postgresql` provider has no table resource, so the
table is created by a `terraform_data` resource that runs the SQL file through
`psql`. It re-runs when the SQL file changes. It uses a Windows PowerShell
interpreter.

## Connect to the database with IAM (step 6)

Install the psql client only (no local server):

```powershell
winget install --id PostgreSQL.PostgreSQL.17 -e --override "--mode unattended --unattendedmodeui none --disable-components server,pgAdmin,stackbuilder"
```

Then, from the repo root:

```powershell
.\scripts\connect-db.ps1
```

The script asks AWS for a 15-minute IAM token (`aws rds generate-db-auth-token`)
and uses it as the password. No database password is stored anywhere.

## Prerequisites (Windows)

```powershell
winget install --id Hashicorp.Terraform -e
winget install --id Amazon.AWSCLI -e
winget install --id Git.Git -e
```

## AWS credentials (never commit or share keys)

```powershell
aws configure --profile edu-platform
aws sts get-caller-identity --profile edu-platform
```

## Usage

```powershell
cd infra
terraform init
terraform plan      # read-only, costs nothing
terraform apply     # creates resources, asks for "yes"
terraform destroy   # removes everything
```

State is local (`infra/terraform.tfstate`, gitignored). See the commented
`backend "s3"` block in `versions.tf` to move it to S3 later.
