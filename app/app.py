"""A small web app that reports its own health as Prometheus metrics.

Endpoints:
  GET  /             hello
  GET  /api/orders   pretend work (10-150 ms) and return some orders
  GET  /health       liveness check used by Docker and the health-check script
  GET  /metrics      Prometheus metrics
  POST /admin/chaos?error_rate=0.5   make a share of /api requests fail (for alert drills)
"""
import random
import time

from flask import Flask, g, jsonify, request
from prometheus_client import CONTENT_TYPE_LATEST, Counter, Histogram, generate_latest

app = Flask(__name__)

REQUESTS = Counter("http_requests_total", "HTTP requests served", ["path", "status"])
LATENCY = Histogram("http_request_duration_seconds", "Time to serve a request", ["path"],
                    buckets=(0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5))
state = {"error_rate": 0.0}


@app.before_request
def start_timer():
    g.start = time.perf_counter()


@app.after_request
def record(response):
    if request.path != "/metrics":
        REQUESTS.labels(request.path, str(response.status_code)).inc()
        LATENCY.labels(request.path).observe(time.perf_counter() - g.start)
    return response


@app.get("/")
def index():
    return jsonify(service="orders-demo", status="ok")


@app.get("/api/orders")
def orders():
    if random.random() < state["error_rate"]:
        return jsonify(error="simulated failure"), 500
    time.sleep(random.uniform(0.01, 0.15))
    return jsonify(orders=[{"id": i, "amount": round(random.uniform(100, 2000), 2)} for i in range(3)])


@app.get("/health")
def health():
    return jsonify(status="up")


@app.post("/admin/chaos")
def chaos():
    rate = float(request.args.get("error_rate", 0))
    if not 0 <= rate <= 1:
        return jsonify(error="error_rate must be between 0 and 1"), 400
    state["error_rate"] = rate
    return jsonify(error_rate=rate)


@app.get("/metrics")
def metrics():
    return generate_latest(), 200, {"Content-Type": CONTENT_TYPE_LATEST}
