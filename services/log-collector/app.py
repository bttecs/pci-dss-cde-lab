import json
import os
from datetime import datetime, timezone
from pathlib import Path

from flask import Flask, jsonify, request

app = Flask(__name__)
evidence_dir = Path("/evidence")
evidence_dir.mkdir(parents=True, exist_ok=True)
events_path = evidence_dir / "security-events.jsonl"


@app.get("/health")
def health():
    return jsonify({"status": "log-collector-ok", "zone": "monitoring"})


@app.post("/events")
def events():
    if request.headers.get("X-Log-Key") != os.environ.get("LOG_SHARED_KEY"):
        return jsonify({"error": "forbidden"}), 403
    event = request.get_json(force=True)
    event.setdefault("received_at", datetime.now(timezone.utc).isoformat())
    with events_path.open("a", encoding="utf-8") as handle:
        handle.write(json.dumps(event, sort_keys=True) + "\n")
    return jsonify({"status": "recorded"})


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
