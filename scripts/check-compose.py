import json
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def load_compose_config():
    result = subprocess.run(
        ["docker", "compose", "config", "--format", "json"],
        cwd=ROOT,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    if result.returncode != 0:
        print(result.stderr.strip(), file=sys.stderr)
        return None
    return json.loads(result.stdout)


def fail(message):
    print(f"FAIL: {message}")
    return False


def main():
    config = load_compose_config()
    if config is None:
        return 2

    services = config["services"]
    networks = config["networks"]
    checks = []

    for name in ["corp", "cde_app", "cde_data", "mgmt", "monitoring"]:
        checks.append(networks[name].get("internal") is True or fail(f"{name} must be internal"))

    checks.append("ports" not in services["payment-api"] or fail("payment-api must not publish host ports"))
    checks.append("ports" not in services["token-vault"] or fail("token-vault must not publish host ports"))
    checks.append("ports" not in services["cde-postgres"] or fail("cde-postgres must not publish host ports"))
    checks.append("corp" not in services["payment-api"]["networks"] or fail("payment-api must not join corp network"))
    checks.append("corp" not in services["cde-postgres"]["networks"] or fail("cde-postgres must not join corp network"))
    checks.append("cde_data" not in services["edge-waf"]["networks"] or fail("edge-waf must not join cde_data network"))

    if all(checks):
        print("PASS: compose segmentation model matches expected guardrails")
        return 0
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
