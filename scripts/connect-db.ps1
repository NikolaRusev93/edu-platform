# Step 6: connect to the edu database with psql using an IAM auth token.
# Usage (from the repo root):  .\scripts\connect-db.ps1
# The token is valid for 15 minutes and is only used to open the connection.

param(
    [string]$AwsProfile = "edu-platform",
    [string]$Region  = "eu-north-1",
    [string]$DbUser  = "edu_iam_user"
)

$ErrorActionPreference = "Stop"

$psql = (Get-Command psql -ErrorAction SilentlyContinue).Source
if (-not $psql) { $psql = "C:\Program Files\PostgreSQL\17\bin\psql.exe" }
if (-not (Test-Path $psql)) { throw "psql not found. Install it with: winget install PostgreSQL.PostgreSQL.17" }

$dbHost = terraform -chdir="$PSScriptRoot\..\infra" output -raw db_endpoint

$env:PGPASSWORD = aws rds generate-db-auth-token `
    --hostname $dbHost --port 5432 --username $DbUser `
    --region $Region --profile $AwsProfile

try {
    & $psql "host=$dbHost port=5432 dbname=edu user=$DbUser sslmode=require"
}
finally {
    Remove-Item Env:\PGPASSWORD -ErrorAction SilentlyContinue
}
