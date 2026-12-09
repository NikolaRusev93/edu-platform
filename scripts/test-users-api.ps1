# Task 2: try every /v1/users route against the deployed API.
# Usage (from the repo root, after terraform apply):  .\scripts\test-users-api.ps1
# Checks that API Gateway rejects a bad body, then creates a test user, reads it,
# edits it, deletes it, and checks it is gone.

$ErrorActionPreference = "Stop"

$api = terraform -chdir="$PSScriptRoot\..\infra" output -raw api_url
if (-not $api) { throw "No api_url output. Run terraform apply in infra first." }
$api = $api.TrimEnd("/")
$email = "test-$(Get-Random)@example.com"

Write-Host "POST   $api/v1/users with a bad body (expect 400 from API Gateway)"
$status = $null
try {
    Invoke-RestMethod -Method Post -Uri "$api/v1/users" -ContentType "application/json" `
        -Body '{"email":"not-an-email","nickname":"x"}' | Out-Null
}
catch {
    if (-not $_.Exception.Response) { throw }
    $status = [int]$_.Exception.Response.StatusCode
}
if ($status -ne 400) { throw "Expected 400 for an invalid body, got $(if ($status) { $status } else { 'success' })." }

Write-Host "POST   $api/v1/users"
$user = Invoke-RestMethod -Method Post -Uri "$api/v1/users" -ContentType "application/json" `
    -Body (@{ email = $email; fullName = "Test Student" } | ConvertTo-Json)
$user | Format-List

Write-Host "GET    $api/v1/users/$($user.id)"
Invoke-RestMethod -Method Get -Uri "$api/v1/users/$($user.id)" | Format-List

Write-Host "PUT    $api/v1/users/$($user.id)"
Invoke-RestMethod -Method Put -Uri "$api/v1/users/$($user.id)" -ContentType "application/json" `
    -Body (@{ fullName = "Test Teacher"; role = "teacher" } | ConvertTo-Json) | Format-List

Write-Host "DELETE $api/v1/users/$($user.id)"
Invoke-RestMethod -Method Delete -Uri "$api/v1/users/$($user.id)"

$status = $null
try {
    Invoke-RestMethod -Method Get -Uri "$api/v1/users/$($user.id)" | Out-Null
}
catch {
    # Works in Windows PowerShell 5.1 and PowerShell 7.
    if (-not $_.Exception.Response) { throw }
    $status = [int]$_.Exception.Response.StatusCode
}
if ($status -ne 404) { throw "Expected 404 after DELETE, got $(if ($status) { $status } else { 200 })." }
Write-Host "GET after DELETE returned 404 as expected. All routes work." -ForegroundColor Green
