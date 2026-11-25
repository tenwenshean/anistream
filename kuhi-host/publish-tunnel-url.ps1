# Keeps the website pointed at this machine's kuhi tunnel.
# Every 30 s it reads the quick tunnel's current address from cloudflared and,
# when it changed, saves it to Supabase (app_config) for the site to read.
$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$secret = (Get-Content (Join-Path $here "tunnel-secret.txt") -Raw).Trim()

# the site's public Supabase settings
$envFile = "D:\watchanime\anistream\.env.local"
$vars = @{}
Get-Content $envFile | ForEach-Object {
  if ($_ -match '^\s*([A-Z_]+)\s*=\s*(.+?)\s*$') { $vars[$Matches[1]] = $Matches[2].Trim('"') }
}
$supabaseUrl = $vars["NEXT_PUBLIC_SUPABASE_URL"]
$key = $vars["NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY"]
if (-not $key) { $key = $vars["NEXT_PUBLIC_SUPABASE_ANON_KEY"] }

function Get-TunnelUrl {
  foreach ($port in 20241..20245) {
    try {
      $r = Invoke-RestMethod "http://127.0.0.1:$port/quicktunnel" -TimeoutSec 2
      if ($r.hostname) { return "https://$($r.hostname)" }
    } catch {}
  }
  return $null
}

$published = $null
while ($true) {
  $url = Get-TunnelUrl
  if ($url -and $url -ne $published) {
    try {
      $body = @{ secret = $secret; url = $url } | ConvertTo-Json
      Invoke-RestMethod "$supabaseUrl/rest/v1/rpc/set_kuhi_url" -Method Post `
        -Headers @{ apikey = $key } -ContentType "application/json" -Body $body | Out-Null
      $published = $url
      Write-Host "$(Get-Date -Format T)  site now uses $url" -ForegroundColor Green
    } catch {
      Write-Host "$(Get-Date -Format T)  couldn't save $url : $($_.Exception.Message)" -ForegroundColor Yellow
    }
  } elseif (-not $url) {
    Write-Host "$(Get-Date -Format T)  waiting for the tunnel..."
  }
  Start-Sleep -Seconds 30
}
