param(
  [string]$Team = "duck",
  [string]$Run = "run_output.json",
  [string]$Out = "score.json",
  [string]$ScoreBinary = "observathon-score"
)

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

if (-not (Test-Path ".\$ScoreBinary")) {
  throw "Missing Linux binary .\$ScoreBinary"
}
if (-not (Test-Path $Run)) {
  throw "Missing run file: $Run"
}

$env:DOCKER_CONFIG = Join-Path $PSScriptRoot ".docker_tmp"
New-Item -ItemType Directory -Force -Path $env:DOCKER_CONFIG | Out-Null

$work = (Get-Location).Path
docker run --rm `
  -v "${work}:/work" `
  -w /work `
  ubuntu:24.04 `
  bash -lc "chmod +x ./$ScoreBinary && ./$ScoreBinary --run $Run --findings solution/findings.json --team $Team --out $Out"

if ($LASTEXITCODE -ne 0) {
  throw "score failed with exit code $LASTEXITCODE"
}

Write-Host "Done. Score: $Out"
