from app.config import Settings


def test_neon_and_render_urls_get_the_psycopg_driver():
    neon = "postgresql://u:p@ep-x.aws.neon.tech/neondb?sslmode=require&channel_binding=require"
    assert Settings(database_url=neon).database_url == (
        "postgresql+psycopg://u:p@ep-x.aws.neon.tech/neondb?sslmode=require&channel_binding=require"
    )
    assert Settings(database_url="postgres://u:p@h/db").database_url == "postgresql+psycopg://u:p@h/db"
    already = "postgresql+psycopg://u:p@h/db"
    assert Settings(database_url=already).database_url == already


def test_cors_regex():
    assert Settings(app_env="production").cors_origin_regex is None
    assert Settings(app_env="development").cors_origin_regex is not None
    assert Settings(app_env="production", cors_origin_regex_extra="x").cors_origin_regex == "x"
