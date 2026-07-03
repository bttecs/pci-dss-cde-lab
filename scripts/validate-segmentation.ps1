param(
  [string]$ComposeProject = "pci-dss-cde-lab"
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$EvidenceDir = Join-Path $Root "evidence"
New-Item -ItemType Directory -Force -Path $EvidenceDir | Out-Null

function ConvertTo-BashPath {
  param([string]$Path)

  $escapedPath = $Path.Replace("'", "'\''")
  $bashPath = bash -lc "wslpath -a '$escapedPath'"
  if ($LASTEXITCODE -ne 0) {
    throw "Failed to convert path for bash writes: $Path"
  }
  return $bashPath.Trim()
}

function Set-EvidenceContent {
  param(
    [string]$Path,
    [string]$Content
  )

  $bashPath = ConvertTo-BashPath $Path
  $escapedBashPath = $bashPath.Replace("'", "'\''")
  $Content | bash -lc "cat > '$escapedBashPath'"
  if ($LASTEXITCODE -ne 0) {
    throw "Failed to write evidence file: $Path"
  }
}

function Invoke-Probe {
  param(
    [string]$Name,
    [string]$Container,
    [string]$Target,
    [bool]$ShouldPass
  )

  $cmd = "if command -v curl >/dev/null 2>&1; then curl -fsS --connect-timeout 3 --max-time 5 $Target >/tmp/probe.out 2>/tmp/probe.err; else wget -qO /tmp/probe.out -T 5 $Target >/tmp/probe.err 2>&1; fi"
  docker compose -p $ComposeProject exec -T $Container sh -lc $cmd | Out-Null
  $passed = $LASTEXITCODE -eq 0
  $status = if ($passed -eq $ShouldPass) { "PASS" } else { "FAIL" }

  [pscustomobject]@{
    name = $Name
    container = $Container
    target = $Target
    expected = if ($ShouldPass) { "reachable" } else { "blocked" }
    observed = if ($passed) { "reachable" } else { "blocked" }
    status = $status
  }
}

Push-Location $Root
try {
  $results = @(
    Invoke-Probe "corp-to-dmz-allowed" "corp-app" "http://edge-waf:8080/health" $true
    Invoke-Probe "corp-to-cde-api-denied" "corp-app" "http://payment-api:8080/health" $false
    Invoke-Probe "jumpbox-to-dmz-allowed" "jumpbox" "http://edge-waf:8080/health" $true
    Invoke-Probe "edge-to-cde-api-allowed" "edge-waf" "http://payment-api:8080/health" $true
    Invoke-Probe "edge-to-cde-db-denied" "edge-waf" "http://cde-postgres:5432" $false
    Invoke-Probe "payment-to-vault-allowed" "payment-api" "http://token-vault:8080/health" $true
    Invoke-Probe "payment-to-logs-allowed" "payment-api" "http://log-collector:8080/health" $true
  )

  $timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
  $jsonPath = Join-Path $EvidenceDir "segmentation-validation-$timestamp.json"
  $txtPath = Join-Path $EvidenceDir "segmentation-validation-$timestamp.txt"

  Set-EvidenceContent $jsonPath ($results | ConvertTo-Json -Depth 4)
  Set-EvidenceContent $txtPath ($results | Format-Table -AutoSize | Out-String)
  $results | Format-Table -AutoSize

  if ($results.status -contains "FAIL") {
    Write-Error "One or more segmentation checks failed. See $jsonPath"
  }

  Write-Host "Evidence written to $jsonPath"
}
finally {
  Pop-Location
}
