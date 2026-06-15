param(
  [string]$GeminiApiKey = $env:GOOGLE_API_KEY,
  [string]$Model = "gemini-3.5-flash",
  [int]$Concurrency = 8,
  [string]$Out = "run_output.json"
)

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

if (-not $GeminiApiKey) {
  throw "Missing Gemini key. Set `$env:GOOGLE_API_KEY first or pass -GeminiApiKey."
}

$env:GEMINI_API_KEY = $GeminiApiKey
$env:GOOGLE_API_KEY = $GeminiApiKey
$runtimeTmp = Join-Path $PSScriptRoot ".pyi_tmp"
Unblock-File ".\observathon-sim.exe" -ErrorAction SilentlyContinue
Remove-Item -Recurse -Force $runtimeTmp -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $runtimeTmp | Out-Null
$env:TEMP = $runtimeTmp
$env:TMP = $runtimeTmp

$tmpConfig = Join-Path $PSScriptRoot ".tmp.config.gemini.json"
$config = Get-Content "solution\config.gemini.json" -Raw | ConvertFrom-Json
$config.model = $Model
$json = $config | ConvertTo-Json -Depth 10
[System.IO.File]::WriteAllText($tmpConfig, $json, [System.Text.UTF8Encoding]::new($false))

python harness\selfcheck.py
& ".\observathon-sim.exe" --config $tmpConfig --wrapper "solution\wrapper.py" --out $Out --concurrency $Concurrency
if ($LASTEXITCODE -ne 0) {
  throw "observathon-sim.exe failed with exit code $LASTEXITCODE"
}

Write-Host "Done. Output: $Out"
Write-Host "Logs: logs\*.log"
