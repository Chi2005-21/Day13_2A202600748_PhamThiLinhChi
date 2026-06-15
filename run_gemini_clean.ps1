param(
  [string]$GeminiApiKey = $env:GOOGLE_API_KEY,
  [string]$Model = "gemini-3.5-flash",
  [int]$Concurrency = 8,
  [string]$Out = "run_output.json"
)

$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
Set-Location $root

if (-not $GeminiApiKey) {
  throw "Missing Gemini key. Set `$env:GOOGLE_API_KEY first or pass -GeminiApiKey."
}

$exe = Join-Path $root "observathon-sim.exe"
if (-not (Test-Path $exe)) {
  throw "Missing observathon-sim.exe at $exe"
}

$hash = Get-FileHash $exe -Algorithm SHA256
$item = Get-Item $exe
Write-Host "Binary: $($item.FullName)"
Write-Host "Size:   $($item.Length) bytes"
Write-Host "SHA256: $($hash.Hash)"

Unblock-File $exe -ErrorAction SilentlyContinue

$runDir = Join-Path $root ".run"
$tmpDir = Join-Path $runDir "tmp"
Remove-Item -Recurse -Force $runDir -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $runDir | Out-Null
New-Item -ItemType Directory -Force -Path $tmpDir | Out-Null

Copy-Item $exe (Join-Path $runDir "observathon-sim.exe") -Force
Unblock-File (Join-Path $runDir "observathon-sim.exe") -ErrorAction SilentlyContinue

$env:GEMINI_API_KEY = $GeminiApiKey
$env:GOOGLE_API_KEY = $GeminiApiKey
$env:TEMP = $tmpDir
$env:TMP = $tmpDir

$tmpConfig = Join-Path $runDir "config.gemini.json"
$config = Get-Content (Join-Path $root "solution\config.gemini.json") -Raw | ConvertFrom-Json
$config.model = $Model
$config | ConvertTo-Json -Depth 10 | Set-Content $tmpConfig -Encoding UTF8

python (Join-Path $root "harness\selfcheck.py")

Push-Location $runDir
try {
  & ".\observathon-sim.exe" --config $tmpConfig --wrapper (Join-Path $root "solution\wrapper.py") --out (Join-Path $root $Out) --concurrency $Concurrency
  if ($LASTEXITCODE -ne 0) {
    throw "observathon-sim.exe failed with exit code $LASTEXITCODE"
  }
}
finally {
  Pop-Location
}

Write-Host "Done. Output: $Out"
Write-Host "Logs: logs\*.log"
