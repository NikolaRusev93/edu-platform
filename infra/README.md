# edu-platform infrastructure

Terraform for the educational app, built step by step in `eu-north-1`.
Each task lands on its own branch and is merged into `main` through a PR.

`main.tf` puts five modules together: `vpc`, `database`, `lambda`,
`api_gateway_account` and `api_gateway` (all in `modules/`). File names below are
where things live now, after the split in task 4.

| Task | What | Files |
|---|---|---|
| 1 | Terraform project, AWS provider, profile `edu-platform` | `versions.tf`, `variables.tf`, `main.tf`, `outputs.tf` |
| 2 | VPC across 3 AZs: 3 public + 3 private subnets, no NAT gateway | `modules/vpc/` |
| 3 | RDS for PostgreSQL 17 on free-tier db.t4g.micro, 20 GB, test settings | `modules/database/rds.tf` |
| 4 | Database in a public subnet, publicly accessible, port 5432 open only to `db_allowed_cidrs` | `modules/database/rds.tf`, `terraform.tfvars` |
| 5 | IAM database authentication on, `rds-db:connect` policy for IAM user `terraform` as DB user `edu_iam_user` | `rds.tf`, `iam_db_auth.tf` in `modules/database/` |
| 6 | `edu_iam_user` login (member of `rds_iam`) via the PostgreSQL provider; local `psql` connects with an IAM token | `modules/database/postgres.tf`, `versions.tf` (provider), `../scripts/connect-db.mjs` |
| 7 | `app` schema (PostgreSQL provider) and `app.users` table (Flyway migration run by Terraform as `edu_iam_user` with an IAM token) | `postgres.tf`, `db_migrations.tf`, `migrations/V1__create_users_table.sql` in `modules/database/` |

**Task 2: users API**

| Part | What | Files |
|---|---|---|
| 1 | DB login `edu_api` (IAM auth) allowed only `SELECT/INSERT/UPDATE/DELETE` on `app.users` | `users_api_db.tf`, `migrations/V2__grant_api_user.sql` in `modules/database/` |
| 2 | Lambda (Node.js 22, arm64) in the private subnets; DB security group lets in the Lambda's security group on 5432 | `modules/lambda/`, `modules/database/users_api_access.tf` (security groups) |
| 3 | API Gateway: `POST /v1/users`, `GET`/`PUT`/`DELETE /v1/users/{id}`, throttled to 10 req/s, access logs | `modules/api_gateway/` |

**Task 3: request validation**

| Part | What | Files |
|---|---|---|
| 1 | HTTP API replaced by a REST API, since only REST APIs validate bodies. JSON schema models `CreateUser` and `UpdateUser`, a request validator, and a JSON `400` gateway response. The API URL now ends in the stage name (`/dev`). | `modules/api_gateway/` |
| 2 | Lambda accepts REST API events and keeps its own checks | `modules/lambda/code/src/handler.mjs` |
| 3 | Account-level CloudWatch role for API Gateway (REST APIs need it to write access logs) | `modules/api_gateway_account/` |

**Task 4: restructuring (Flyway migrations and modules)**

| Part | What | Files |
|---|---|---|
| 1 | SQL moved from `sql/` to Flyway migrations `V1__create_users_table.sql`, `V2__grant_api_user.sql`; Flyway settings | `modules/database/migrations/`, `modules/database/flyway.toml` |
| 2 | One `terraform_data` runs `node scripts/flyway.mjs migrate` whenever a migration changes. The old PowerShell-based resources are dropped from state with `removed` blocks, which deletes nothing in the database. | `modules/database/db_migrations.tf`, `moved.tf` |
| 3 | PowerShell scripts replaced by Node.js scripts that work on Windows, macOS and Linux | `../scripts/*.mjs` |
| 4 | Everything split into five modules. The Lambda's source and the Flyway migrations live inside the module that uses them. | `main.tf`, `modules/` |
| 5 | `moved` blocks, so resources that already exist are renamed in the state, not recreated | `moved.tf` |

Note for step 7: the `cyrilgdn/postgresql` provider has no table resource, so
tables are Flyway migrations. Terraform runs them through
`scripts/flyway.mjs`, which gets an IAM token and passes it to Flyway in an
environment variable. The command is plain `node ...`, so the same
configuration applies from Windows, macOS or Linux.

## Connect to the database with IAM (step 6)

Install the psql client (see Prerequisites in the main README), then, from the
repo root:

```sh
node scripts/connect-db.mjs
```

The script asks AWS for a 15-minute IAM token (`aws rds generate-db-auth-token`)
and uses it as the password. No database password is stored anywhere.

## Deploy and try the users API (task 2)

Needs Node.js, to install the Lambda's two packages (`pg`, `@aws-sdk/rds-signer`):

```sh
npm ci --omit=dev --prefix infra/modules/lambda/code
terraform -chdir=infra init      # sets up the modules and providers
terraform -chdir=infra apply
node scripts/test-users-api.mjs
```

`terraform apply` refuses to run if `node_modules` is missing there.
Run `npm ci --omit=dev` again whenever `package.json` changes.

The Lambda never stores a password: it signs a 15-minute IAM token for
`edu_api` itself, using its own role, which may only `rds-db:connect` as
`edu_api`. Logs: `aws logs tail /aws/lambda/edu-platform-dev-users-api --follow --profile edu-platform`.

On `terraform destroy`, AWS can take up to ~20 minutes to release the Lambda's
network interfaces before the subnets and security groups can be deleted.

## Prerequisites

Terraform, AWS CLI v2, Node.js 22+ and the Flyway CLI: see the table in the
main README for Windows, macOS and Linux install commands.

## AWS credentials (never commit or share keys)

```sh
aws configure --profile edu-platform
aws sts get-caller-identity --profile edu-platform
```

## Usage

```sh
cd infra
terraform init
terraform plan      # read-only, costs nothing
terraform apply     # creates resources, asks for "yes"
terraform destroy   # removes everything
```

State is local (`infra/terraform.tfstate`, gitignored). See the commented
`backend "s3"` block in `versions.tf` to move it to S3 later.
