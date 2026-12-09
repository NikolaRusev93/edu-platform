# Run a SQL file against the edu database as an IAM-authenticated user.
# Used by Terraform (infra/postgres.tf) for step 7, and usable by hand:
#   .\scripts\run-sql.ps1 -DbHost <endpoint> -SqlFile .\sql\001_create_users.sql

param(
    # Defaults come from environment variables so Terraform can pass them safely.
    [string]$DbHost  = $env:DB_HOST,
    [string]$SqlFile = $env:SQL_FILE,
    [string]$DbUser     = "edu_iam_user",
    [string]$DbName     = "edu",
    [string]$AwsProfile = "edu-platform",
    [string]$Region     = "eu-north-1"
)

$ErrorActionPreference = "Stop"

if (-not $DbHost -or -not $SqlFile) { throw "Pass -DbHost and -SqlFile (or set DB_HOST and SQL_FILE)." }

$psql = (Get-Command psql -ErrorAction SilentlyContinue).Source
if (-not $psql) { $psql = "C:\Program Files\PostgreSQL\17\bin\psql.exe" }
if (-not (Test-Path $psql)) { throw "psql not found. Install it with: winget install PostgreSQL.PostgreSQL.17" }

$env:PGPASSWORD = aws rds generate-db-auth-token `
    --hostname $DbHost --port 5432 --username $DbUser `
    --region $Region --profile $AwsProfile
if ($LASTEXITCODE -ne 0) { throw "Could not get an IAM auth token." }

try {
    & $psql "host=$DbHost port=5432 dbname=$DbName user=$DbUser sslmode=require" `
        -v ON_ERROR_STOP=1 -f $SqlFile
    if ($LASTEXITCODE -ne 0) { throw "psql failed with exit code $LASTEXITCODE." }
}
finally {
    Remove-Item Env:\PGPASSWORD -ErrorAction SilentlyContinue
}
