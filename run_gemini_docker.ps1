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

if (-not (Test-Path ".\observathon-sim")) {
  throw "Missing Linux binary .\observathon-sim"
}

$env:DOCKER_CONFIG = Join-Path $PSScriptRoot ".docker_tmp"
New-Item -ItemType Directory -Force -Path $env:DOCKER_CONFIG | Out-Null

$tmpConfig = Join-Path $PSScriptRoot "solution\config.json"
$config = Get-Content "solution\config.gemini.json" -Raw | ConvertFrom-Json
$config.model = $Model
$json = $config | ConvertTo-Json -Depth 10
[System.IO.File]::WriteAllText($tmpConfig, $json, [System.Text.UTF8Encoding]::new($false))

docker build -f Dockerfile.observathon -t observathon-runner .
if ($LASTEXITCODE -ne 0) {
  throw "docker build failed with exit code $LASTEXITCODE"
}

$work = (Get-Location).Path
docker run --rm `
  -e GOOGLE_API_KEY="$GeminiApiKey" `
  -e GEMINI_API_KEY="$GeminiApiKey" `
  -v "${work}:/work" `
  -w /work `
  observathon-runner `
  bash -lc "python3 harness/selfcheck.py && python3 -m json.tool solution/config.json | head -40 && chmod +x ./observathon-sim && ./observathon-sim --practice --config solution/config.json --wrapper solution/wrapper.py --out $Out --concurrency $Concurrency"

if ($LASTEXITCODE -ne 0) {
  throw "docker run failed with exit code $LASTEXITCODE"
}

Write-Host "Done. Output: $Out"
Write-Host "Logs: logs\*.log"
