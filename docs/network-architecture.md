# Network Architecture

## Business Scenario

The simulated business is a retailer with corporate systems, a public payment channel, payment processing services, a token vault, a transaction database, administrative access, and centralized security logging.

The CDE is intentionally small:

- `payment-api`: accepts PAN in memory, sends it to tokenization, stores token and last4.
- `token-vault`: tokenization boundary.
- `cde-postgres`: stores transaction records without sensitive authentication data.

## Zones

| Zone | CIDR | CDE | Purpose |
| --- | --- | --- | --- |
| DMZ | `172.28.10.0/24` | No | Public ingress through `edge-waf`. |
| Corporate | `172.28.20.0/24` | No | Back-office and user systems. |
| CDE App | `172.28.30.0/24` | Yes | Payment application and token vault. |
| CDE Data | `172.28.40.0/24` | Yes | Payment database only. |
| Management | `172.28.50.0/24` | No | Jumpbox and administrative paths. |
| Monitoring | `172.28.60.0/24` | No | Security event collection. |

## Isolation Controls

- Only `edge-waf` publishes a host port.
- CDE networks are Docker `internal` networks and are not reachable directly from the host or corporate zone.
- `corp-app` shares only `corp` and `dmz`; it cannot resolve or route directly to CDE services.
- `edge-waf` reaches `payment-api` but is not attached to `cde_data`, preventing direct database access from the DMZ.
- `payment-api` can reach only the token vault, database, and logging collector needed for the payment workflow.
- `cde-postgres` is attached only to `cde_data`.

## Production Adaptation

| Lab Control | Production Equivalent |
| --- | --- |
| Docker internal networks | Private subnets, VLANs, VRFs, route tables, and security groups. |
| Nginx edge proxy | WAF, API gateway, reverse proxy, DDoS protection, TLS termination. |
| Compose labels | Asset inventory, CMDB tags, policy-as-code metadata. |
| PowerShell probes | Approved segmentation test plan and assessor evidence. |
| Log collector | SIEM, immutable log storage, alert rules, retention policy. |
| Static secrets | KMS, Vault, cloud secret manager, rotation and dual control. |

## Scope Reduction Decisions

- Store tokens and last4, never full PAN.
- Do not store CVV or sensitive authentication data.
- Keep corporate systems out of all CDE networks.
- Force all customer traffic through a controlled DMZ ingress.
- Keep management access separate and testable.
