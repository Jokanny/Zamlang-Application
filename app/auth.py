"""Bearer-token login for the mobile and web app.

Tokens are signed with SECRET_KEY and carry only the user id, so there is no
token table. They expire after TOKEN_MAX_AGE_DAYS.
"""

from __future__ import annotations

from functools import wraps

from flask import current_app, g, jsonify, request
from itsdangerous import BadSignature, URLSafeTimedSerializer

from .db import User, db

_SALT = "zamlang-auth"


def _serializer() -> URLSafeTimedSerializer:
    return URLSafeTimedSerializer(current_app.config["SECRET_KEY"], salt=_SALT)


def issue_token(user: User) -> str:
    return _serializer().dumps({"uid": user.id})


def user_from_token(token: str) -> User | None:
    max_age = current_app.config["TOKEN_MAX_AGE_DAYS"] * 24 * 3600
    try:
        data = _serializer().loads(token, max_age=max_age)
    except BadSignature:  # also covers SignatureExpired
        return None
    return db.session.get(User, data.get("uid"))


def login_required(view):
    @wraps(view)
    def wrapped(*args, **kwargs):
        header = request.headers.get("Authorization", "")
        scheme, _, token = header.partition(" ")
        user = user_from_token(token) if scheme.lower() == "bearer" and token else None
        if user is None:
            return jsonify({"error": "Please log in."}), 401
        g.user = user
        return view(*args, **kwargs)
    return wrapped
