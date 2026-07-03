import os
import uuid
from datetime import datetime, timezone

import psycopg
import requests
from flask import Flask, jsonify, request

app = Flask(__name__)


def emit(event_type, payload):
    url = os.environ.get("LOG_COLLECTOR_URL")
    if not url:
        return
    body = {
        "source": "payment-api",
        "event_type": event_type,
        "timestamp": datetime.now(timezone.utc).isoformat(),
        "payload": payload,
    }
    headers = {"X-Log-Key": os.environ.get("LOG_SHARED_KEY", "")}
    try:
        requests.post(url, json=body, headers=headers, timeout=2)
    except requests.RequestException:
        pass


def db_conn():
    return psycopg.connect(
        host=os.environ["DB_HOST"],
        dbname=os.environ["DB_NAME"],
        user=os.environ["DB_USER"],
        password=os.environ["DB_PASSWORD"],
    )


def validate_payment(data):
    required = ["merchant_id", "amount_cents", "currency", "pan", "exp", "cvv"]
    missing = [field for field in required if field not in data]
    if missing:
        return f"missing fields: {', '.join(missing)}"
    pan = str(data["pan"])
    if not pan.isdigit() or len(pan) < 12 or len(pan) > 19:
        return "PAN must be 12 to 19 digits"
    if int(data["amount_cents"]) <= 0:
        return "amount_cents must be positive"
    return None


@app.get("/health")
def health():
    return jsonify({"status": "payment-api-ok", "zone": "cde_app"})


@app.post("/pay")
def pay():
    data = request.get_json(force=True, silent=False)
    error = validate_payment(data)
    if error:
        emit("payment_rejected", {"reason": error, "merchant_id": data.get("merchant_id")})
        return jsonify({"error": error}), 400

    pan = str(data["pan"])
    last4 = pan[-4:]

    token_response = requests.post(
        os.environ["TOKEN_VAULT_URL"],
        json={"pan": pan, "merchant_id": data["merchant_id"]},
        timeout=5,
    )
    token_response.raise_for_status()
    token = token_response.json()["token"]

    transaction_id = str(uuid.uuid4())
    with db_conn() as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                INSERT INTO payment_transactions
                  (id, merchant_id, amount_cents, currency, token, pan_last4, auth_status)
                VALUES (%s, %s, %s, %s, %s, %s, %s)
                """,
                (
                    transaction_id,
                    data["merchant_id"],
                    int(data["amount_cents"]),
                    data["currency"],
                    token,
                    last4,
                    "approved",
                ),
            )

    emit(
        "payment_approved",
        {
            "transaction_id": transaction_id,
            "merchant_id": data["merchant_id"],
            "amount_cents": int(data["amount_cents"]),
            "pan_last4": last4,
        },
    )
    return jsonify(
        {
            "transaction_id": transaction_id,
            "status": "approved",
            "token": token,
            "pan_last4": last4,
        }
    )


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
