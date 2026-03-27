import logging
import os

from flask import Flask, jsonify, request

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
    ],
)
logger = logging.getLogger(__name__)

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
    data = request.get_json(silent=True)
    if not data or "message" not in data:
        return jsonify({"error": "JSON body with 'message' field required"}), 400
    message = data["message"]
    logger.info("POST /log: %s", message)
    with open(LOG_FILE, "a") as f:
        f.write(message + "\n")
    return jsonify({"logged": message}), 201


@app.route("/logs")
def get_logs():
    logger.info("GET /logs called")
    if not os.path.exists(LOG_FILE):
        return "", 200
    with open(LOG_FILE, "r") as f:
        content = f.read()
    return content, 200, {"Content-Type": "text/plain; charset=utf-8"}


if __name__ == "__main__":
    logger.info("Starting app on port %d (log level: %s)", PORT, LOG_LEVEL)
    app.run(host="0.0.0.0", port=PORT)
