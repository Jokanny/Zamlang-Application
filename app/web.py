"""Serves the Flutter web build, so one URL gives both the app and the API."""

from __future__ import annotations

from pathlib import Path

from flask import Blueprint, current_app, jsonify, send_from_directory

web = Blueprint("web", __name__)


@web.get("/", defaults={"path": ""})
@web.get("/<path:path>")
def flutter_app(path: str):
    build = Path(current_app.config["CLIENT_WEB_DIR"])
    if not (build / "index.html").exists():
        return jsonify({
            "name": "Zamlang Learn API",
            "hint": "Build the app with `flutter build web` in client/ to serve it here.",
        })
    if path and (build / path).is_file():
        return send_from_directory(build, path)
    # Unknown paths go to the app, which does its own routing.
    return send_from_directory(build, "index.html")
