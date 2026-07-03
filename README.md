# PCI-DSS CDE Isolation Lab

This project is a complete simulated business environment for isolating a Cardholder Data Environment (CDE) from the rest of a company network. It is built to be runnable as a local lab, documented for audit evidence, and adaptable to real business infrastructure.

The lab models a small retailer that accepts payment requests through a DMZ edge proxy, processes them in a CDE application zone, stores only tokens in a CDE data zone, and sends security telemetry to a monitoring zone. Corporate systems have no direct route into the CDE.

## What This Includes

- Docker Compose network segmentation for DMZ, corporate, CDE app, CDE data, management, and monitoring zones.
- A reverse proxy/WAF simulation that exposes the only public entry point.
- A payment API that never stores raw PAN and uses a token vault.
- A token vault and Postgres database isolated from non-CDE networks.
- A corporate app used to prove blocked access to CDE services.
- A management jumpbox for controlled administrative testing.
- A log collector for centralized evidence.
- Validation scripts that produce segmentation and audit evidence.
- PCI-DSS 4.0 control mapping and operational runbooks.

## Architecture

```mermaid
flowchart LR
    Internet["Customer / Internet"] --> Edge["DMZ Edge Proxy"]
    Corp["Corporate Zone"] -. no direct CDE route .- CDEApp["CDE App Zone"]
    Admin["Admin Workstation"] --> Jump["Management Jumpbox"]
    Jump --> Edge
    Edge --> Pay["Payment API"]
    Pay --> Vault["Token Vault"]
    Pay --> DB["CDE Postgres"]
    Pay --> Logs["Monitoring Log Collector"]
    Vault --> Logs
```

## Quick Start

1. Copy the example environment file:

   ```powershell
   Copy-Item .env.example .env
   ```

2. Start the lab:

   ```powershell
   docker compose up --build -d
   ```

3. Send a simulated payment:

   ```powershell
   Invoke-RestMethod -Method Post http://localhost:8443/pay `
     -ContentType application/json `
     -Body '{"merchant_id":"store-100","amount_cents":2599,"currency":"USD","pan":"4111111111111111","exp":"12/30","cvv":"123"}'
   ```

4. Validate segmentation:

   ```powershell
   .\scripts\validate-segmentation.ps1
   ```

5. Generate evidence:

   ```powershell
   .\scripts\generate-evidence.ps1
   ```

Evidence is written to `evidence/`.

## Intended Adaptation Path

Use this lab as a blueprint for real environments:

- Replace Docker networks with cloud VPC subnets, VLANs, security groups, route tables, and firewalls.
- Replace the Nginx simulation with a managed WAF, reverse proxy, or API gateway.
- Replace the toy token vault with an HSM-backed or PCI-validated tokenization provider.
- Replace static secrets with a secret manager and rotation policy.
- Send logs to a production SIEM with retention, alerting, and immutable storage.
- Add vulnerability scanning, file integrity monitoring, endpoint protection, and change control workflows.

## Security Note

This is a simulation for architecture, training, and implementation planning. It is not a PCI-certified environment by itself. Real PCI-DSS compliance requires validated scope, policies, procedures, secure SDLC, vulnerability management, access reviews, penetration testing, logging retention, and assessor review.
