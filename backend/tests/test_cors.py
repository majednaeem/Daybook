def test_flutter_web_dev_origin_is_allowed(client):
    r = client.options(
        "/api/v1/auth/login",
        headers={
            "Origin": "http://localhost:53124",
            "Access-Control-Request-Method": "POST",
            "Access-Control-Request-Headers": "content-type,authorization",
        },
    )
    assert r.status_code == 200
    assert r.headers["access-control-allow-origin"] == "http://localhost:53124"


def test_unknown_origin_is_not_allowed(client):
    r = client.get("/api/v1/health", headers={"Origin": "https://evil.example.com"})
    assert "access-control-allow-origin" not in r.headers
