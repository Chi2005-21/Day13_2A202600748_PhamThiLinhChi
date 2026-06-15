param(
  [string]$Model = "llama3.1:8b",
  [string]$BaseUrl = "http://host.docker.internal:11434/v1",
  [int]$Concurrency = 4,
  [string]$Out = "run_output.json"
)

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

if (-not (Test-Path ".\observathon-sim")) {
  throw "Missing Linux binary .\observathon-sim"
}

$env:DOCKER_CONFIG = Join-Path $PSScriptRoot ".docker_tmp"
New-Item -ItemType Directory -Force -Path $env:DOCKER_CONFIG | Out-Null

$config = Get-Content "solution\config.local.json" -Raw | ConvertFrom-Json
$config.model = $Model
$json = $config | ConvertTo-Json -Depth 10
[System.IO.File]::WriteAllText((Join-Path $PSScriptRoot "solution\config.json"), $json, [System.Text.UTF8Encoding]::new($false))

docker build -f Dockerfile.observathon -t observathon-runner .
if ($LASTEXITCODE -ne 0) {
  throw "docker build failed with exit code $LASTEXITCODE"
}

$work = (Get-Location).Path
docker run --rm `
  -e LOCAL_BASE_URL="$BaseUrl" `
  -e OPENAI_API_KEY="ollama" `
  -v "${work}:/work" `
  -w /work `
  observathon-runner `
  bash -lc "python3 harness/selfcheck.py && python3 -m json.tool solution/config.json | head -40 && chmod +x ./observathon-sim && ./observathon-sim --practice --config solution/config.json --wrapper solution/wrapper.py --out $Out --concurrency $Concurrency"

if ($LASTEXITCODE -ne 0) {
  throw "docker run failed with exit code $LASTEXITCODE"
}

Write-Host "Done. Output: $Out"
Write-Host "Logs: logs\*.log"
