import os
import time

import requests


def probe(name, url):
    try:
        response = requests.get(url, timeout=3)
        print(f"{name}: {response.status_code} {response.text[:80]}", flush=True)
    except requests.RequestException as exc:
        print(f"{name}: blocked or unreachable ({exc.__class__.__name__})", flush=True)


while True:
    probe("dmz_edge_health", os.environ["PUBLIC_PAYMENT_URL"])
    probe("direct_cde_health", os.environ["DIRECT_CDE_URL"])
    time.sleep(60)
