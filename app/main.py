import logging
import os

from flask import Flask, jsonify, request, Response
from prometheus_client import Counter, Histogram, generate_latest, CONTENT_TYPE_LATEST

# Configuration
LOG_LEVEL = os.environ.get("LOG_LEVEL", "INFO").upper()
PORT = int(os.environ.get("PORT", 5000))
WELCOME_TITLE = os.environ.get("WELCOME_TITLE", "Welcome to the custom app")
LOG_FILE = os.environ.get("LOG_FILE", "/app/logs/app.log")

# Ensure log directory exists
os.makedirs(os.path.dirname(LOG_FILE), exist_ok=True)

# Configure logging
logging.basicConfig(
    level=getattr(logging, LOG_LEVEL, logging.INFO),
    format="%(asctime)s [%(levelname)s] %(message)s",
    handlers=[
        logging.StreamHandler(),
        logging.FileHandler(LOG_FILE),
    ],
)
logger = logging.getLogger(__name__)

# Prometheus metrics
log_requests_total = Counter(
    "log_requests_total",
    "Total number of POST /log requests",
    ["status"],
)
log_request_duration_seconds = Histogram(
    "log_request_duration_seconds",
    "Duration of POST /log requests in seconds",
)

app = Flask(__name__)


@app.route("/")
def index():
    logger.info("GET / called")
    return WELCOME_TITLE


@app.route("/status")
def status():
    logger.info("GET /status called")
    return jsonify({"status": "ok"})


@app.route("/log", methods=["POST"])
def post_log():
    with log_request_duration_seconds.time():
        data = request.get_json(silent=True)
        if not data or "message" not in data:
            log_requests_total.labels(status="error").inc()
            return jsonify({"error": "JSON body with 'message' field required"}), 400
        message = data["message"]
        logger.info("POST /log: %s", message)
        log_requests_total.labels(status="success").inc()
        return jsonify({"logged": message}), 201


@app.route("/logs")
def get_logs():
    logger.info("GET /logs called")
    if not os.path.exists(LOG_FILE):
        return "", 200
    with open(LOG_FILE, "r") as f:
        content = f.read()
    return content, 200, {"Content-Type": "text/plain; charset=utf-8"}


@app.route("/metrics")
def metrics():
    return Response(generate_latest(), mimetype=CONTENT_TYPE_LATEST)


if __name__ == "__main__":
    logger.info("Starting app on port %d (log level: %s)", PORT, LOG_LEVEL)
    app.run(host="0.0.0.0", port=PORT)
