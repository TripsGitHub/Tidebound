# Publish Tidebound to Roblox without touching Studio's UI.
#
#   1. Save the place in Studio (Studio MCP save_place, or Ctrl+S). That makes a saved version.
#   2. Run: powershell -ExecutionPolicy Bypass -File scripts\publish.ps1
#      It downloads the latest saved version (or -Version N) and publishes it.
#   Or publish a place file you already have: scripts\publish.ps1 -File C:\path\Tidebound.rbxl
#
# API key: env var ROBLOX_API_KEY, or the file %USERPROFILE%\.roblox-api-key (one line).
# Never put the key in the repo.

param(
    [int]$Version = 0,
    [string]$File = ""
)

$ErrorActionPreference = "Stop"
$UniverseId = 10779129453
$PlaceId    = 110797383162916

$key = $env:ROBLOX_API_KEY
$keyFile = Join-Path $env:USERPROFILE ".roblox-api-key"
if (-not $key -and (Test-Path $keyFile)) { $key = (Get-Content $keyFile -Raw).Trim() }
if (-not $key) { throw "No API key. Put it in $keyFile or set ROBLOX_API_KEY." }
$auth = @{ "x-api-key" = $key }

if (-not $File) {
    $File = Join-Path $env:TEMP "tidebound-publish.rbxl"
    $url = "https://apis.roblox.com/asset-delivery-api/v1/assetId/$PlaceId"
    if ($Version -gt 0) { $url += "/version/$Version" }
    Write-Host "Downloading saved place$(if ($Version) { " v$Version" })..."
    $h = $auth + @{ "Roblox-Place-Id" = "$PlaceId"; "Accept" = "application/json" }
    $r = Invoke-WebRequest -UseBasicParsing -Uri $url -Headers $h
    $loc = $null
    try { $loc = ($r.Content | ConvertFrom-Json).location } catch {}
    if ($loc) {
        Invoke-WebRequest -UseBasicParsing -Uri $loc -OutFile $File
    } else {
        [IO.File]::WriteAllBytes($File, $r.RawContentStream.ToArray())
    }
}

$size = (Get-Item $File).Length
if ($size -lt 1000) { throw "Place file $File is only $size bytes; download failed." }
Write-Host ("Publishing {0} ({1:N1} MB)..." -f $File, ($size / 1MB))

$pub = "https://apis.roblox.com/universes/v1/$UniverseId/places/$PlaceId/versions?versionType=Published"
$res = Invoke-RestMethod -Method Post -Uri $pub -Headers $auth -ContentType "application/octet-stream" -InFile $File
Write-Host "Published Tidebound version $($res.versionNumber)."
