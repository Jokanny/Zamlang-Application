"""App configuration, read from the environment (and a local .env file)."""

from __future__ import annotations

import os
import secrets
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def _load_dotenv(path: Path) -> None:
    if not path.exists():
        return
    for raw in path.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, _, value = line.partition("=")
        os.environ.setdefault(key.strip(), value.strip().strip('"').strip("'"))


_load_dotenv(ROOT / ".env")


class Config:
    # WAMP's MySQL 8.4 listens on 3306 with user root and an empty password by default.
    SQLALCHEMY_DATABASE_URI = os.environ.get(
        "DATABASE_URL",
        "mysql+pymysql://root:@127.0.0.1:3306/zamlang_learn?charset=utf8mb4",
    )
    SQLALCHEMY_ENGINE_OPTIONS = {"pool_pre_ping": True, "pool_recycle": 280}
    # Signs login tokens. Without a fixed key every restart logs everyone out.
    SECRET_KEY = os.environ.get("SECRET_KEY") or secrets.token_hex(32)
    TOKEN_MAX_AGE_DAYS = int(os.environ.get("TOKEN_MAX_AGE_DAYS", "30"))
    CONTENT_DIR = os.environ.get("CONTENT_DIR", str(ROOT / "content"))
    # The Flutter web build, served at / when it exists (flutter build web).
    CLIENT_WEB_DIR = os.environ.get("CLIENT_WEB_DIR", str(ROOT.parent / "client" / "build" / "web"))
    # Origins allowed to call the API from a browser, comma separated. "*" is
    # fine while the API uses bearer tokens and no cookies.
    CORS_ORIGINS = os.environ.get("CORS_ORIGINS", "*")
    AUTO_CREATE_TABLES = False


class TestConfig(Config):
    TESTING = True
    SQLALCHEMY_DATABASE_URI = "sqlite:///:memory:"
    SQLALCHEMY_ENGINE_OPTIONS: dict = {}
    SECRET_KEY = "test"
    AUTO_CREATE_TABLES = True
