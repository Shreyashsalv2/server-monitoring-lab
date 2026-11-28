import pytest

from app import app, state


@pytest.fixture()
def client():
    state["error_rate"] = 0.0
    return app.test_client()


def metric_value(client, name, **labels):
    """Read one sample from /metrics, e.g. http_requests_total{path="/health",status="200"}."""
    text = client.get("/metrics").get_data(as_text=True)
    want = ",".join(f'{k}="{v}"' for k, v in labels.items())
    for line in text.splitlines():
        if line.startswith(name + "{") and want in line:
            return float(line.rsplit(" ", 1)[1])
    return 0.0


def test_health(client):
    r = client.get("/health")
    assert r.status_code == 200 and r.get_json() == {"status": "up"}


def test_requests_are_counted(client):
    before = metric_value(client, "http_requests_total", path="/health", status="200")
    client.get("/health")
    client.get("/health")
    assert metric_value(client, "http_requests_total", path="/health", status="200") == before + 2


def test_latency_is_recorded(client):
    client.get("/api/orders")
    assert metric_value(client, "http_request_duration_seconds_count", path="/api/orders") >= 1


def test_chaos_makes_requests_fail_and_counts_them(client):
    assert client.post("/admin/chaos?error_rate=1").status_code == 200
    before = metric_value(client, "http_requests_total", path="/api/orders", status="500")
    assert client.get("/api/orders").status_code == 500
    assert metric_value(client, "http_requests_total", path="/api/orders", status="500") == before + 1
    client.post("/admin/chaos?error_rate=0")
    assert client.get("/api/orders").status_code == 200


def test_chaos_rejects_bad_values(client):
    assert client.post("/admin/chaos?error_rate=2").status_code == 400


def test_metrics_endpoint_is_prometheus_text(client):
    r = client.get("/metrics")
    assert r.status_code == 200 and "text/plain" in r.headers["Content-Type"]
    assert "# TYPE http_requests_total counter" in r.get_data(as_text=True)
