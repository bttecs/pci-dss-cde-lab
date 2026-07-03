import hashlib
import hmac
import os
from datetime import datetime, timezone

import requests
from flask import Flask, jsonify, request

app = Flask(__name__)


def emit(event_type, payload):
    url = os.environ.get("LOG_COLLECTOR_URL")
    if not url:
        return
    body = {
        "source": "token-vault",
        "event_type": event_type,
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "payload": payload,
    }
    headers = {"X-Log-Key": os.environ.get("LOG_SHARED_KEY", "")}
    try:
        requests.post(url, json=body, headers=headers, timeout=2)
    except requests.RequestException:
        pass


@app.get("/health")
def health():
    return jsonify({"status": "token-vault-ok", "zone": "cde_app"})


@app.post("/tokenize")
def tokenize():
    data = request.get_json(force=True)
    pan = str(data["pan"])
    merchant_id = str(data.get("merchant_id", "unknown"))
    pepper = os.environ["TOKEN_PEPPER"].encode("utf-8")
    digest = hmac.new(pepper, f"{merchant_id}:{pan}".encode("utf-8"), hashlib.sha256).hexdigest()
    token = f"tok_{digest[:24]}"
    emit("pan_tokenized", {"merchant_id": merchant_id, "pan_last4": pan[-4:]})
    return jsonify({"token": token, "pan_last4": pan[-4:]})


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
