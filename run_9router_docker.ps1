param(
  [string]$RouterApiKey = $env:OPENAI_API_KEY,
  [string]$Model = "codex-5.4",
  [string]$BaseUrl = "http://localhost:20128/v1",
  [ValidateSet("practice", "public", "private")]
  [string]$Phase = "practice",
  [string]$SimBinary = "observathon-sim",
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
  if (-not $RouterApiKey -and $env:OPENAI_API_KEY) { $RouterApiKey = $env:OPENAI_API_KEY }
  if (-not $RouterApiKey -and $env:NINEROUTER_API_KEY) { $RouterApiKey = $env:NINEROUTER_API_KEY }
  if (-not $RouterApiKey -and $env:LLM_KEY) { $RouterApiKey = $env:LLM_KEY }
  if ($env:OPENAI_MODEL) {
    $Model = $env:OPENAI_MODEL
  } elseif ($Model -eq "codex-5.4" -and $env:LLM_MODEL) {
    $Model = $env:LLM_MODEL
  }
  if ($env:OPENAI_BASE_URL) {
    $BaseUrl = $env:OPENAI_BASE_URL
  } elseif ($env:LLM_URL) {
    $BaseUrl = $env:LLM_URL
  }
}

if (-not $RouterApiKey) {
  throw "Missing key. Set OPENAI_API_KEY in .env or pass -RouterApiKey."
}

if ($BaseUrl -match "^http://localhost:") {
  $BaseUrl = $BaseUrl -replace "^http://localhost:", "http://host.docker.internal:"
}
elseif ($BaseUrl -match "^http://127\.0\.0\.1:") {
  $BaseUrl = $BaseUrl -replace "^http://127\.0\.0\.1:", "http://host.docker.internal:"
}

if (-not (Test-Path ".\$SimBinary")) {
  throw "Missing Linux binary .\$SimBinary"
}

$env:DOCKER_CONFIG = Join-Path $PSScriptRoot ".docker_tmp"
New-Item -ItemType Directory -Force -Path $env:DOCKER_CONFIG | Out-Null

$config = Get-Content "solution\config.json" -Raw | ConvertFrom-Json
$config.model = $Model
$json = $config | ConvertTo-Json -Depth 10
[System.IO.File]::WriteAllText((Join-Path $PSScriptRoot "solution\config.json"), $json, [System.Text.UTF8Encoding]::new($false))

Write-Host "9router API base: $BaseUrl"
Write-Host "Model: $Model"
Write-Host "Phase: $Phase"
Write-Host "Binary: $SimBinary"

docker build -f Dockerfile.observathon -t observathon-runner .
if ($LASTEXITCODE -ne 0) {
  throw "docker build failed with exit code $LASTEXITCODE"
}

$work = (Get-Location).Path
$phaseArgs = if ($Phase -eq "practice") { "--practice" } else { "--testset $Phase" }
docker run --rm `
  -e ROUTER_BASE_URL="$BaseUrl" `
  -e ROUTER_API_KEY="$RouterApiKey" `
  -e LOCAL_BASE_URL="http://127.0.0.1:8765/v1" `
  -e OPENAI_BASE_URL="http://127.0.0.1:8765/v1" `
  -e OPENAI_API_KEY="router-proxy" `
  -v "${work}:/work" `
  -w /work `
  observathon-runner `
  bash -lc "python3 router_proxy.py > router_proxy.log 2>&1 & python3 harness/selfcheck.py && python3 -m json.tool solution/config.json | head -40 && chmod +x ./$SimBinary && ./$SimBinary $phaseArgs --config solution/config.json --wrapper solution/wrapper.py --out $Out --concurrency $Concurrency"

if ($LASTEXITCODE -ne 0) {
  throw "docker run failed with exit code $LASTEXITCODE"
}

Write-Host "Done. Output: $Out"
Write-Host "Logs: logs\*.log"
