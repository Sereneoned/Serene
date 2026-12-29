<#
.SYNOPSIS
  Build Shirone for https://sereneoned.cn/ (root base "/") and deploy atomically
  to Alibaba Cloud Hangzhou server (47.97.125.55:/var/www/serene) over SSH.
#>
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$KeyPath = Join-Path $env:USERPROFILE ".ssh\aliyun_serene_ed25519"
$HostAddr = "root@47.97.125.55"

if (-not (Test-Path $KeyPath)) {
  throw "Deploy SSH key not found: $KeyPath"
}

Push-Location $RepoRoot
try {
  $env:SHIRONE_SITE_URL = "https://sereneoned.cn/"
  $env:SHIRONE_BASE_PATH = "/"
  Write-Host "[deploy-aliyun] Building root-domain bundle (https://sereneoned.cn/)..."
  pnpm.cmd build
  if ($LASTEXITCODE -ne 0) { throw "pnpm build failed" }

  Write-Host "[deploy-aliyun] Syncing dist/ to $HostAddr:/var/www/serene ..."
  tar -C "$RepoRoot\dist" -cf - . | ssh -i $KeyPath $HostAddr "mkdir -p /var/www/serene_new && tar -xf - -C /var/www/serene_new && rm -rf /var/www/serene_old && mv /var/www/serene /var/www/serene_old && mv /var/www/serene_new /var/www/serene && rm -rf /var/www/serene_old && du -sh /var/www/serene"
  if ($LASTEXITCODE -ne 0) { throw "Remote extract/swap failed" }

  Write-Host "[deploy-aliyun] Done. Checking HTTP 200 on 47.97.125.55 ..."
  ssh -i $KeyPath $HostAddr "curl -sI http://127.0.0.1/ | head -n 5"
} finally {
  Remove-Item Env:\SHIRONE_SITE_URL -ErrorAction SilentlyContinue
  Remove-Item Env:\SHIRONE_BASE_PATH -ErrorAction SilentlyContinue
  Pop-Location
}
