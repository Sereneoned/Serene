<#
.SYNOPSIS
  Build Shirone for https://sereneoned.cn/ (root base "/") and deploy atomically
  to Alibaba Cloud Hangzhou server (47.97.125.55:/var/www/serene) over SSH/SCP.
  By default excludes the 140 MB static music MP3 folder (preserved on server)
  so routine post deploys upload only ~14 MB in seconds; pass -IncludeMusic to re-sync MP3s.
#>
param(
  [switch]$IncludeMusic
)
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$KeyPath = Join-Path $env:USERPROFILE ".ssh\aliyun_serene_ed25519"
$HostAddr = "root@47.97.125.55"
$Archive = Join-Path $env:TEMP "shirone_aliyun_dist.tar.gz"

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

  if (Test-Path $Archive) { Remove-Item $Archive -Force }
  Write-Host "[deploy-aliyun] Packing dist/ -> $Archive (IncludeMusic=$IncludeMusic)..."
  if ($IncludeMusic) {
    tar -C "$RepoRoot\dist" -czf $Archive .
  } else {
    tar -C "$RepoRoot\dist" --exclude="./assets/music/url" --exclude="assets/music/url" -czf $Archive .
  }
  if ($LASTEXITCODE -ne 0) { throw "tar pack failed" }

  Write-Host "[deploy-aliyun] Uploading archive ($([math]::Round((Get-Item $Archive).Length/1MB,2)) MB) to $HostAddr ..."
  scp -i $KeyPath $Archive "${HostAddr}:/tmp/shirone_dist.tar.gz"
  if ($LASTEXITCODE -ne 0) { throw "scp upload failed" }

  Write-Host "[deploy-aliyun] Extracting and atomically swapping /var/www/serene ..."
  $remoteCmd = if ($IncludeMusic) {
    "rm -rf /var/www/serene_new /var/www/serene_old && mkdir -p /var/www/serene_new && tar -xzf /tmp/shirone_dist.tar.gz -C /var/www/serene_new && rm -f /tmp/shirone_dist.tar.gz && mv /var/www/serene /var/www/serene_old && mv /var/www/serene_new /var/www/serene && rm -rf /var/www/serene_old && du -sh /var/www/serene"
  } else {
    "rm -rf /var/www/serene_new /var/www/serene_old && mkdir -p /var/www/serene_new && tar -xzf /tmp/shirone_dist.tar.gz -C /var/www/serene_new && rm -f /tmp/shirone_dist.tar.gz && if [ -d /var/www/serene/assets/music/url ]; then mkdir -p /var/www/serene_new/assets/music && mv /var/www/serene/assets/music/url /var/www/serene_new/assets/music/url; fi && mv /var/www/serene /var/www/serene_old && mv /var/www/serene_new /var/www/serene && rm -rf /var/www/serene_old && du -sh /var/www/serene"
  }
  ssh -i $KeyPath $HostAddr $remoteCmd
  if ($LASTEXITCODE -ne 0) { throw "Remote extract/swap failed" }

  Write-Host "[deploy-aliyun] Done. Checking HTTP 200 on 47.97.125.55 ..."
  ssh -i $KeyPath $HostAddr "curl -sI http://127.0.0.1/ | head -n 5"
} finally {
  if (Test-Path $Archive) { Remove-Item $Archive -Force -ErrorAction SilentlyContinue }
  Remove-Item Env:\SHIRONE_SITE_URL -ErrorAction SilentlyContinue
  Remove-Item Env:\SHIRONE_BASE_PATH -ErrorAction SilentlyContinue
  Pop-Location
}
