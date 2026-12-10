import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from app import create_app, db  # noqa: E402
from app.config import TestConfig  # noqa: E402


@pytest.fixture
def app(tmp_path):
    class Config(TestConfig):
        CLIENT_WEB_DIR = str(tmp_path / "no-web-build")

    app = create_app(Config)
    yield app
    with app.app_context():
        db.drop_all()


@pytest.fixture
def client(app):
    return app.test_client()


def signup(client, username="chanda", password="mwapoleni123"):
    r = client.post("/api/auth/signup", json={"username": username, "display_name": "Chanda", "password": password})
    return {"Authorization": f"Bearer {r.json['token']}"}


@pytest.fixture
def auth(client):
    """Headers for a freshly signed-up learner."""
    return signup(client)
