# Keeps the website pointed at this machine's kuhi tunnel.
# Every 30 s it reads the quick tunnel's current address from cloudflared and,
# when it changed, saves it to a public GitHub Gist for the site to read.
$ErrorActionPreference = "Stop"

$gistId = if ($env:KUHI_GIST_ID) { $env:KUHI_GIST_ID } else { "c76e438597e71a3cdf387c0d355f56cc" }
$token = $env:GITHUB_TOKEN
if (-not $token) {
  $token = (& gh auth token 2>$null | Out-String).Trim()
}
if (-not $token) {
  throw "GitHub CLI is not authenticated and GITHUB_TOKEN is not set. Run 'gh auth login' first."
}

function Get-TunnelUrl {
  foreach ($port in 20241..20245) {
    try {
      $r = Invoke-RestMethod "http://127.0.0.1:$port/quicktunnel" -TimeoutSec 2
      if ($r.hostname -and ("https://$($r.hostname)" -match '^https://[a-z0-9.-]+$')) {
        return "https://$($r.hostname)"
      }
    } catch {}
  }
  return $null
}

$headers = @{
  Authorization          = "Bearer $token"
  Accept                 = "application/vnd.github+json"
  "X-GitHub-Api-Version" = "2022-11-28"
}

$published = $null
while ($true) {
  $url = Get-TunnelUrl
  if ($url -and $url -ne $published) {
    try {
      $gistContent = @{ url = $url } | ConvertTo-Json -Compress
      $body = @{
        files = @{
          "kuhi-url.json" = @{
            content = $gistContent
          }
        }
      } | ConvertTo-Json -Depth 4
      Invoke-RestMethod "https://api.github.com/gists/$gistId" -Method Patch `
        -Headers $headers -ContentType "application/json" -Body $body | Out-Null
      $published = $url
      Write-Host "$(Get-Date -Format T)  site now uses $url" -ForegroundColor Green
    } catch {
      Write-Host "$(Get-Date -Format T)  couldn't save $url : $($_.Exception.Message)" -ForegroundColor Yellow
    }
  } elseif (-not $url) {
    Write-Host "$(Get-Date -Format T)  waiting for the tunnel..."
    Start-Sleep -Seconds 3
    continue
  }
  Start-Sleep -Seconds 30
}
