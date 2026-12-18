def test_health_returns_ok(client):
    response = client.get("/api/v1/health")
    assert response.status_code == 200
    body = response.json()
    assert body["status"] == "ok"
    assert body["database"] == "ok"


def test_unknown_route_returns_404(client):
    assert client.get("/api/v1/does-not-exist").status_code == 404
