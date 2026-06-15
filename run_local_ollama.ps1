param(
  [string]$Model = "llama3.1:8b-instruct",
  [string]$BaseUrl = "http://localhost:11434/v1",
  [int]$Concurrency = 4,
  [string]$Out = "run_output.json"
)

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

$env:LOCAL_BASE_URL = $BaseUrl
$env:OPENAI_API_KEY = "ollama"
$runtimeTmp = Join-Path $PSScriptRoot ".pyi_tmp"
New-Item -ItemType Directory -Force -Path $runtimeTmp | Out-Null
$env:TEMP = $runtimeTmp
$env:TMP = $runtimeTmp

$tmpConfig = Join-Path $PSScriptRoot ".tmp.config.local.json"
$config = Get-Content "solution\config.local.json" -Raw | ConvertFrom-Json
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
