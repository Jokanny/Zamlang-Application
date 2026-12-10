from datetime import date, datetime, timedelta

from app import db
from app.db import XpEvent
from app.progress import current_streak
from conftest import signup


def _answers_for(app, language, lesson_id):
    lesson = app.extensions["courses"][language].lesson(lesson_id)
    return [ex["answers"][0] if ex["type"] == "translate" else ex["answer"] for ex in lesson.exercises]


def _play(app, client, auth, language, lesson_id, wrong_first=False):
    start = client.post(f"/api/lessons/{language}/{lesson_id}/start", headers=auth)
    assert start.status_code == 200
    attempt = start.json["attempt_id"]
    answers = _answers_for(app, language, lesson_id)
    for public in start.json["exercises"]:
        assert "answer" not in public and "answers" not in public
        url = f"/api/attempts/{attempt}/answer"
        if wrong_first:
            assert not client.post(url, json={"index": public["index"], "response": "zzz"}, headers=auth).json["correct"]
            wrong_first = False
        assert client.post(url, json={"index": public["index"], "response": answers[public["index"]]}, headers=auth).json["correct"]
    return client.post(f"/api/attempts/{attempt}/complete", headers=auth)


def test_signup_and_login(client):
    assert client.post("/api/auth/signup", json={"username": "mulenga", "password": "short"}).status_code == 400
    assert client.post("/api/auth/signup", json={"username": "mulenga", "password": "longenough1"}).status_code == 201
    assert client.post("/api/auth/signup", json={"username": "mulenga", "password": "longenough1"}).status_code == 409
    assert client.post("/api/auth/login", json={"username": "mulenga", "password": "nope"}).status_code == 401

    r = client.post("/api/auth/login", json={"username": "mulenga", "password": "longenough1"})
    me = client.get("/api/me", headers={"Authorization": f"Bearer {r.json['token']}"})
    assert me.json == {"user": {"id": 1, "username": "mulenga", "display_name": "mulenga"}, "xp": 0, "streak": 0}


def test_api_requires_valid_token(client):
    assert client.get("/api/courses").status_code == 401
    assert client.get("/api/courses", headers={"Authorization": "Bearer forged"}).status_code == 401


def test_courses_list_and_detail(client, auth):
    courses = client.get("/api/courses", headers=auth).json["courses"]
    assert {c["language"] for c in courses} >= {"bemba", "nyanja"}
    # Courses with lessons come first; planned languages follow, with no lessons.
    flags = [c["coming_soon"] for c in courses]
    assert flags == sorted(flags) and flags[0] is False and flags[-1] is True
    tonga = next(c for c in courses if c["language"] == "tonga")
    assert tonga["coming_soon"] and tonga["lesson_count"] == 0 and tonga["native_name"] == "ChiTonga"
    assert client.post("/api/lessons/tonga/anything/start", headers=auth).status_code == 404
    detail = client.get("/api/courses/nyanja", headers=auth).json
    lessons = detail["units"][0]["lessons"]
    assert lessons[0]["unlocked"] and not lessons[1]["unlocked"]
    assert client.get("/api/courses/klingon", headers=auth).status_code == 404


def test_full_lesson_earns_xp_and_unlocks_next(app, client, auth):
    assert client.post("/api/lessons/bemba/greet_thanks/start", headers=auth).status_code == 403

    result = _play(app, client, auth, "bemba", "greet_hello").json
    assert result == {"xp": 15, "accuracy": 1.0, "total_xp": 15, "streak": 1}

    assert client.post("/api/lessons/bemba/greet_thanks/start", headers=auth).status_code == 200


def test_mistakes_lower_accuracy_and_bonus(app, client, auth):
    result = _play(app, client, auth, "nyanja", "greet_hello", wrong_first=True).json
    assert result["xp"] == 10
    assert result["accuracy"] < 1.0


def test_attempt_cannot_be_completed_twice_or_early(app, client, auth):
    attempt = client.post("/api/lessons/bemba/greet_hello/start", headers=auth).json["attempt_id"]
    assert client.post(f"/api/attempts/{attempt}/complete", headers=auth).status_code == 400

    done = _play(app, client, auth, "bemba", "greet_hello")
    assert done.status_code == 200
    replay_id = int(done.request.path.split("/")[3])
    assert client.post(f"/api/attempts/{replay_id}/complete", headers=auth).status_code == 400


def test_attempts_belong_to_their_learner(client, auth):
    attempt = client.post("/api/lessons/bemba/greet_hello/start", headers=auth).json["attempt_id"]
    other = signup(client, username="bwalya")
    assert client.post(f"/api/attempts/{attempt}/answer", json={"index": 0, "response": "x"}, headers=other).status_code == 404


def test_answer_rejects_bad_index(client, auth):
    attempt = client.post("/api/lessons/bemba/greet_hello/start", headers=auth).json["attempt_id"]
    url = f"/api/attempts/{attempt}/answer"
    assert client.post(url, json={"index": 99, "response": "x"}, headers=auth).status_code == 400
    assert client.post(url, json={"index": "0", "response": "x"}, headers=auth).status_code == 400
    assert client.post(url, json={"index": True, "response": "x"}, headers=auth).status_code == 400


def test_cors_preflight_for_web_app(client):
    r = client.options("/api/courses", headers={"Origin": "http://localhost:8080"})
    assert r.status_code == 204
    assert r.headers["Access-Control-Allow-Origin"] == "*"
    assert "Authorization" in r.headers["Access-Control-Allow-Headers"]


def test_root_explains_missing_web_build(client):
    assert client.get("/").json["name"] == "Zamlang Learn API"


def test_streak_counts_consecutive_days(app, auth):
    today = date(2026, 11, 3)
    with app.app_context():
        for days_ago in (1, 2, 3, 5):
            db.session.add(XpEvent(user_id=1, language="bemba", lesson_id="x", xp=10,
                                   created_at=datetime.combine(today - timedelta(days=days_ago), datetime.min.time())))
        db.session.commit()
        # Not practised yet today: the streak from yesterday still counts.
        assert current_streak(1, today=today) == 3
        assert current_streak(1, today=today + timedelta(days=2)) == 0
