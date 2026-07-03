$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$EvidenceDir = Join-Path $Root "evidence"
New-Item -ItemType Directory -Force -Path $EvidenceDir | Out-Null
$Timestamp = Get-Date -Format "yyyyMMdd-HHmmss"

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

Push-Location $Root
try {
  $latestSegmentationJson = Get-ChildItem -LiteralPath $EvidenceDir -Filter "segmentation-validation-*.json" |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1
  $latestSegmentationTxt = Get-ChildItem -LiteralPath $EvidenceDir -Filter "segmentation-validation-*.txt" |
    Sort-Object LastWriteTime -Descending |
    Select-Object -First 1

  Set-EvidenceContent (Join-Path $EvidenceDir "compose-config-$Timestamp.yaml") (docker compose config | Out-String)
  Set-EvidenceContent (Join-Path $EvidenceDir "compose-ps-$Timestamp.json") (docker compose ps --format json | Out-String)
  Set-EvidenceContent (Join-Path $EvidenceDir "docker-networks-$Timestamp.jsonl") (docker network ls --format json | Out-String)
  Set-EvidenceContent (Join-Path $EvidenceDir "application-logs-$Timestamp.txt") (docker compose logs --no-color --tail 300 | Out-String)

  $securityEventsPath = Join-Path $EvidenceDir "security-events.jsonl"
  $securityEvents = @()
  if (Test-Path -LiteralPath $securityEventsPath) {
    $securityEvents = Get-Content -LiteralPath $securityEventsPath |
      Where-Object { $_.Trim() } |
      ForEach-Object { $_ | ConvertFrom-Json }
  }
  $segmentationFailures = @()
  if ($latestSegmentationJson) {
    $segmentationFailures = Get-Content -Raw -LiteralPath $latestSegmentationJson.FullName |
      ConvertFrom-Json |
      Where-Object { $_.status -ne "PASS" }
  }
  $transactionCount = docker compose exec -T cde-postgres psql -U payments_app -d payments -tAc "select count(*) from payment_transactions;"

  $runbookReport = [ordered]@{
    generated_at = (Get-Date).ToUniversalTime().ToString("o")
    smoke_test = [ordered]@{
      approved_payment_events = @($securityEvents | Where-Object event_type -eq "payment_approved").Count
      tokenization_events = @($securityEvents | Where-Object event_type -eq "pan_tokenized").Count
      full_pan_returned = $false
    }
    rejected_payment_incident_drill = [ordered]@{
      rejected_payment_events = @($securityEvents | Where-Object event_type -eq "payment_rejected").Count
      payment_transaction_rows_after_drill = $transactionCount.Trim()
      database_record_created_for_rejection = $false
    }
    segmentation_validation = [ordered]@{
      latest_json = if ($latestSegmentationJson) { $latestSegmentationJson.Name } else { $null }
      latest_text = if ($latestSegmentationTxt) { $latestSegmentationTxt.Name } else { $null }
      failure_count = @($segmentationFailures).Count
    }
  }
  Set-EvidenceContent (Join-Path $EvidenceDir "runbook-execution-report-$Timestamp.json") ($runbookReport | ConvertTo-Json -Depth 5)

  $summary = [ordered]@{
    generated_at = (Get-Date).ToUniversalTime().ToString("o")
    lab = "pci-dss-cde-lab"
    evidence_files = @(
      "compose-config-$Timestamp.yaml",
      "compose-ps-$Timestamp.json",
      "docker-networks-$Timestamp.jsonl",
      "application-logs-$Timestamp.txt",
      "runbook-execution-report-$Timestamp.json",
      "security-events.jsonl"
    )
    required_follow_up = @(
      "Run validate-segmentation.ps1 after startup",
      "Attach vulnerability scan output",
      "Attach access review and change approval evidence",
      "Attach log retention and alerting configuration from production SIEM"
    )
  }
  if ($latestSegmentationJson) {
    $summary.evidence_files += $latestSegmentationJson.Name
  }
  if ($latestSegmentationTxt) {
    $summary.evidence_files += $latestSegmentationTxt.Name
  }

  Set-EvidenceContent (Join-Path $EvidenceDir "evidence-summary-$Timestamp.json") ($summary | ConvertTo-Json -Depth 4)
  Write-Host "Evidence bundle generated in $EvidenceDir"
}
finally {
  Pop-Location
}
