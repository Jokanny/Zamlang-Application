"""Zamlang Learn API: Duolingo-style lessons for Bemba and Nyanja."""

from __future__ import annotations

from pathlib import Path

from flask import Flask, jsonify, request

from .config import Config
from .content import load_all_courses
from .db import db


def create_app(config: type[Config] | None = None) -> Flask:
    app = Flask(__name__)
    app.config.from_object(config or Config)
    app.json.sort_keys = False

    db.init_app(app)

    # Content is validated once at startup: a broken lesson file stops the
    # app here instead of failing halfway through someone's lesson.
    app.extensions["courses"] = load_all_courses(Path(app.config["CONTENT_DIR"]))

    from .routes import api
    from .web import web
    app.register_blueprint(api, url_prefix="/api")
    app.register_blueprint(web)

    _enable_cors(app)

    @app.errorhandler(404)
    def not_found(_):
        return jsonify({"error": "Not found."}), 404

    if app.config.get("AUTO_CREATE_TABLES"):
        with app.app_context():
            db.create_all()

    return app


def _enable_cors(app: Flask) -> None:
    """Let the Flutter web app call the API from another origin, e.g. while
    developing with `flutter run -d chrome`."""
    allowed = {o.strip() for o in app.config["CORS_ORIGINS"].split(",") if o.strip()}

    @app.before_request
    def answer_preflight():
        if request.method == "OPTIONS" and request.path.startswith("/api/"):
            return app.response_class(status=204)
        return None

    @app.after_request
    def add_cors_headers(response):
        origin = request.headers.get("Origin")
        if request.path.startswith("/api/") and origin and ("*" in allowed or origin in allowed):
            response.headers["Access-Control-Allow-Origin"] = "*" if "*" in allowed else origin
            response.headers["Access-Control-Allow-Headers"] = "Authorization, Content-Type"
            response.headers["Access-Control-Allow-Methods"] = "GET, POST, OPTIONS"
            response.headers["Access-Control-Max-Age"] = "3600"
            if "*" not in allowed:
                response.headers["Vary"] = "Origin"
        return response


__all__ = ["create_app", "db"]
