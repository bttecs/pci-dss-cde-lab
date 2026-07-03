# PCI-DSS 4.0 Control Matrix

This matrix maps the lab to core PCI-DSS 4.0 requirements. It is not a replacement for a Report on Compliance, but it gives implementation teams and assessors a concrete starting point.

| PCI-DSS Area | Lab Implementation | Evidence |
| --- | --- | --- |
| 1.1 Network security controls are defined and maintained | Network zones and flows are documented in `policies/segmentation-policy.yaml`. | `docs/network-architecture.md`, `docker-compose.yml` |
| 1.2 Network security controls restrict traffic | Only required services share networks; CDE data has no DMZ or corporate attachment. | `scripts/check-compose.py`, segmentation validation output |
| 1.3 CDE access from untrusted networks is restricted | Only `edge-waf` publishes `8443`; CDE services publish no host ports. | `docker compose config`, `docker compose ps` |
| 2.2 Secure configurations are maintained | Services use minimal Alpine/Python images and explicit configs. | Dockerfiles, generated compose config |
| 3.2 Sensitive authentication data is not stored | CVV is accepted for simulation but never persisted. | `services/payment-api/app.py`, database schema |
| 3.3 PAN is masked when displayed | Payment responses and logs return only token and last4. | API response, `security-events.jsonl` |
| 3.4 PAN is rendered unreadable where stored | Full PAN is not stored; tokenization is used instead. | `db/init.sql`, token vault code |
| 6.2 Custom software is developed securely | Input validation and clear service boundaries are included. | Payment API code and tests to add during adaptation |
| 7.2 Access is least privilege | Database is available only to the payment API over `cde_data`. | Network membership in compose config |
| 8.3 Administrative access is controlled | Jumpbox is isolated to management and DMZ paths in the lab. | `jumpbox` network membership |
| 10.2 Audit logs capture security events | Payment approvals, rejections, and tokenization events are logged. | `security-events.jsonl` |
| 10.5 Audit logs are protected | Logs are centralized in the monitoring zone. | `log-collector` service and evidence volume |
| 11.4 External and internal penetration testing | Segmentation validation script simulates required reachability tests. | `segmentation-validation-*.json` |
| 12.5 PCI scope is documented | Architecture and scope reduction decisions are recorded. | `docs/network-architecture.md` |

## Required Real-World Additions

- Formal firewall rule review and approval workflow.
- Vulnerability scans by an Approved Scanning Vendor where applicable.
- Penetration testing by qualified personnel.
- MFA and centralized identity for all administrative access.
- Centralized secrets management and key rotation.
- Production-grade TLS and certificate lifecycle management.
- File integrity monitoring and endpoint detection.
- Retention policy for logs, evidence, and access reviews.
