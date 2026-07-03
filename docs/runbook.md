# Operations Runbook

## Start

```powershell
Copy-Item .env.example .env
docker compose up --build -d
```

## Smoke Test

```powershell
Invoke-RestMethod -Method Get http://localhost:8443/health

Invoke-RestMethod -Method Post http://localhost:8443/pay `
  -ContentType application/json `
  -Body '{"merchant_id":"store-100","amount_cents":2599,"currency":"USD","pan":"4111111111111111","exp":"12/30","cvv":"123"}'
```

Expected result: payment is approved, response includes `token` and `pan_last4`, and no full PAN is returned.

## Validate Isolation

```powershell
.\scripts\validate-segmentation.ps1
```

Expected result: all checks are `PASS`. Corporate-to-DMZ is reachable, corporate-to-CDE is blocked, edge-to-database is blocked, and payment-to-required-CDE services is reachable.

## Generate Evidence

```powershell
.\scripts\generate-evidence.ps1
```

Store the generated files with the ticket/change record for the lab run.

## Incident Response Drill

1. Send a rejected payment with an invalid PAN.
2. Confirm `payment_rejected` appears in `evidence/security-events.jsonl`.
3. Confirm the rejected request did not create a database record.
4. Preserve the segmentation validation output and application logs.

## Change Control Checklist

- Business owner approved the change.
- CDE scope impact reviewed.
- Firewall or route changes documented.
- Segmentation tests passed after change.
- Logs verified in SIEM.
- Rollback plan documented.

## Shutdown

```powershell
docker compose down
```

To remove lab data:

```powershell
docker compose down -v
```
