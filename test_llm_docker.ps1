$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

$env:DOCKER_CONFIG = Join-Path $PSScriptRoot ".docker_tmp"
New-Item -ItemType Directory -Force -Path $env:DOCKER_CONFIG | Out-Null

docker build -f Dockerfile.observathon -t observathon-runner .
if ($LASTEXITCODE -ne 0) {
  throw "docker build failed with exit code $LASTEXITCODE"
}

$work = (Get-Location).Path
docker run --rm `
  -v "${work}:/work" `
  -w /work `
  observathon-runner `
  python3 llm_smoke_test.py

if ($LASTEXITCODE -ne 0) {
  throw "LLM smoke test failed with exit code $LASTEXITCODE"
}
