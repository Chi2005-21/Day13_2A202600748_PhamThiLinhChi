param(
  [string]$RouterApiKey = $env:OPENROUTER_API_KEY,
  [string]$Model = "openrouter/auto",
  [string]$BaseUrl = "https://openrouter.ai/api/v1",
  [int]$Concurrency = 4,
  [string]$Out = "run_output.json"
)

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

if (Test-Path ".env") {
  Get-Content ".env" | ForEach-Object {
    $line = $_.Trim()
    if (-not $line -or $line.StartsWith("#") -or -not $line.Contains("=")) {
      return
    }
    $name, $value = $line.Split("=", 2)
    $name = $name.Trim()
    $value = $value.Trim().Trim('"').Trim("'")
    [Environment]::SetEnvironmentVariable($name, $value, "Process")
  }
  if (-not $RouterApiKey -and $env:LLM_KEY) { $RouterApiKey = $env:LLM_KEY }
  if ($Model -eq "openrouter/auto" -and $env:LLM_MODEL) { $Model = $env:LLM_MODEL }
  if ($BaseUrl -eq "https://openrouter.ai/api/v1" -and $env:LLM_URL) { $BaseUrl = $env:LLM_URL }
}

if (-not $RouterApiKey) {
  throw "Missing router key. Set `$env:OPENROUTER_API_KEY first or pass -RouterApiKey."
}

if (-not (Test-Path ".\observathon-sim")) {
  throw "Missing Linux binary .\observathon-sim"
}

$env:DOCKER_CONFIG = Join-Path $PSScriptRoot ".docker_tmp"
New-Item -ItemType Directory -Force -Path $env:DOCKER_CONFIG | Out-Null

$config = Get-Content "solution\config.router.json" -Raw | ConvertFrom-Json
$config.model = $Model
$json = $config | ConvertTo-Json -Depth 10
[System.IO.File]::WriteAllText((Join-Path $PSScriptRoot "solution\config.json"), $json, [System.Text.UTF8Encoding]::new($false))

docker build -f Dockerfile.observathon -t observathon-runner .
if ($LASTEXITCODE -ne 0) {
  throw "docker build failed with exit code $LASTEXITCODE"
}

$work = (Get-Location).Path
docker run --rm `
  -e ROUTER_BASE_URL="$BaseUrl" `
  -e ROUTER_API_KEY="$RouterApiKey" `
  -e LOCAL_BASE_URL="http://127.0.0.1:8765/v1" `
  -e OPENAI_BASE_URL="http://127.0.0.1:8765/v1" `
  -e OPENAI_API_KEY="router-proxy" `
  -v "${work}:/work" `
  -w /work `
  observathon-runner `
  bash -lc "python3 router_proxy.py > router_proxy.log 2>&1 & python3 harness/selfcheck.py && python3 -m json.tool solution/config.json | head -40 && chmod +x ./observathon-sim && ./observathon-sim --practice --config solution/config.json --wrapper solution/wrapper.py --out $Out --concurrency $Concurrency"

if ($LASTEXITCODE -ne 0) {
  throw "docker run failed with exit code $LASTEXITCODE"
}

Write-Host "Done. Output: $Out"
Write-Host "Logs: logs\*.log"
