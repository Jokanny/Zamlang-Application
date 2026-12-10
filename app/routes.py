"""JSON API used by the Flutter app (mobile and web).

A lesson attempt is stored in the database: which exercises are still to be
answered correctly and how many mistakes were made. Answers are graded on the
server and never sent to the app before the learner has answered.
"""

from __future__ import annotations

import random
import re
from pathlib import Path

from flask import Blueprint, abort, current_app, g, jsonify, request, send_file
from sqlalchemy import select

from . import audio, progress
from .auth import issue_token, login_required
from .content import Course, Lesson
from .db import LessonAttempt, User, db
from .grader import grade

api = Blueprint("api", __name__)

USERNAME_RE = re.compile(r"^[a-zA-Z0-9_]{3,40}$")
MIN_PASSWORD_LENGTH = 8


# ---- helpers ------------------------------------------------------------

def _courses() -> dict[str, Course]:
    return current_app.extensions["courses"]


def _course_or_404(language: str) -> Course:
    course = _courses().get(language)
    if course is None:
        abort(404)
    return course


def _audio(course: Course, text: str) -> str | None:
    return audio.clip_url(Path(current_app.config["CONTENT_DIR"]), course.language, text)


def _audio_map(course: Course, texts: list[str]) -> dict[str, str]:
    urls = {text: _audio(course, text) for text in texts}
    return {text: url for text, url in urls.items() if url}


def _error(message: str, status: int = 400):
    return jsonify({"error": message}), status


def _body() -> dict:
    data = request.get_json(silent=True)
    return data if isinstance(data, dict) else {}


def _user_json(user: User) -> dict:
    return {"id": user.id, "username": user.username, "display_name": user.display_name}


def _session_json(user: User) -> dict:
    return {"token": issue_token(user), "user": _user_json(user)}


def _instruction(ex: dict, course: Course) -> str:
    target = "English" if ex["to"] == "en" else course.name
    return {
        "multiple_choice": f"Choose the {target} meaning",
        "translate": f"Write this in {target}",
        "word_bank": f"Build this sentence in {target}",
    }[ex["type"]]


def _public_exercise(ex: dict, index: int, course: Course) -> dict:
    """The exercise as the app sees it: no answers, options shuffled."""
    out = {"index": index, "type": ex["type"], "prompt": ex["prompt"],
           "instruction": _instruction(ex, course),
           # Only course-language text has audio; an English prompt has none.
           "prompt_audio": _audio(course, ex["prompt"]) if ex["to"] == "en" else None}
    if ex["type"] == "multiple_choice":
        out["options"] = random.sample(ex["options"], len(ex["options"]))
        if ex["to"] == "target":
            out["option_audio"] = _audio_map(course, ex["options"])
    elif ex["type"] == "word_bank":
        out["tiles"] = random.sample(ex["tiles"], len(ex["tiles"]))
        out["tile_audio"] = _audio_map(course, ex["tiles"])
    return out


def _grade_exercise(ex: dict, response: str, course: Course):
    # Course spelling folds only apply when the answer is in the course language.
    folds = course.spelling_folds if ex["to"] == "target" else []
    if ex["type"] == "translate":
        return grade(response, ex["answers"], folds)
    # Options and tiles are picked, not typed, so there is nothing to forgive.
    return grade(response, [ex["answer"]], folds, allow_typos=False)


def _own_attempt(attempt_id: int) -> LessonAttempt:
    attempt = db.session.get(LessonAttempt, attempt_id)
    if attempt is None or attempt.user_id != g.user.id:
        abort(404)
    return attempt


def _course_summary(course: Course) -> dict:
    return {
        "language": course.language,
        "name": course.name,
        "native_name": course.native_name,
        "draft": course.status.startswith("draft"),
        "coming_soon": course.coming_soon,
    }


# ---- auth ---------------------------------------------------------------

@api.post("/auth/signup")
def signup():
    data = _body()
    username = str(data.get("username", "")).strip()
    display_name = str(data.get("display_name", "")).strip() or username
    password = str(data.get("password", ""))
    if not USERNAME_RE.match(username):
        return _error("Username: 3-40 letters, numbers or underscores.")
    if len(password) < MIN_PASSWORD_LENGTH:
        return _error(f"Password must be at least {MIN_PASSWORD_LENGTH} characters.")
    if db.session.scalar(select(User).where(User.username == username)):
        return _error("That username is taken.", 409)

    user = User(username=username, display_name=display_name[:80])
    user.set_password(password)
    db.session.add(user)
    db.session.commit()
    return jsonify(_session_json(user)), 201


@api.post("/auth/login")
def login():
    data = _body()
    username = str(data.get("username", "")).strip()
    user = db.session.scalar(select(User).where(User.username == username))
    if user is None or not user.check_password(str(data.get("password", ""))):
        return _error("Wrong username or password.", 401)
    return jsonify(_session_json(user))


@api.get("/me")
@login_required
def me():
    return jsonify({
        "user": _user_json(g.user),
        "xp": progress.total_xp(g.user.id),
        "streak": progress.current_streak(g.user.id),
    })


# ---- courses ------------------------------------------------------------

@api.get("/courses")
@login_required
def courses():
    out = []
    # Languages with lessons first, then the ones still being prepared.
    for course in sorted(_courses().values(), key=lambda c: c.coming_soon):
        lesson_ids = {l.id for l in course.lessons}
        completed = progress.completed_lesson_ids(g.user.id, course.language)
        out.append({
            **_course_summary(course),
            "lesson_count": len(lesson_ids),
            "completed_count": len(completed & lesson_ids),
        })
    return jsonify({"courses": out})


@api.get("/courses/<language>")
@login_required
def course_detail(language):
    course = _course_or_404(language)
    completed = progress.completed_lesson_ids(g.user.id, language)
    return jsonify({
        **_course_summary(course),
        "units": [
            {
                "title": unit["title"],
                "lessons": [
                    {"id": lesson.id, "title": lesson.title,
                     "done": lesson.id in completed,
                     "unlocked": progress.is_unlocked(course, lesson.id, completed)}
                    for lesson in unit["lessons"]
                ],
            }
            for unit in course.units
        ],
    })


# ---- lessons ------------------------------------------------------------

@api.post("/lessons/<language>/<lesson_id>/start")
@login_required
def start_lesson(language, lesson_id):
    course = _course_or_404(language)
    lesson: Lesson = course.lesson(lesson_id) or abort(404)
    if not progress.is_unlocked(course, lesson_id, progress.completed_lesson_ids(g.user.id, language)):
        return _error("Finish the previous lesson first.", 403)

    attempt = LessonAttempt(
        user_id=g.user.id, language=language, lesson_id=lesson_id,
        remaining=list(range(len(lesson.exercises))), mistakes=0,
    )
    db.session.add(attempt)
    db.session.commit()
    return jsonify({
        "attempt_id": attempt.id,
        "lesson": {
            "id": lesson.id,
            "title": lesson.title,
            "words": [{**w, "audio": _audio(course, w["word"])} for w in lesson.words],
        },
        "exercises": [_public_exercise(ex, i, course) for i, ex in enumerate(lesson.exercises)],
    })


@api.post("/attempts/<int:attempt_id>/answer")
@login_required
def answer(attempt_id):
    attempt = _own_attempt(attempt_id)
    if attempt.completed:
        return _error("This lesson is already finished.")
    data = _body()
    index = data.get("index")
    response = str(data.get("response", ""))[:500]

    course = _courses()[attempt.language]
    lesson = course.lesson(attempt.lesson_id)
    if type(index) is not int or not 0 <= index < len(lesson.exercises):
        return _error("Unknown exercise.")

    exercise = lesson.exercises[index]
    result = _grade_exercise(exercise, response, course)
    if result.correct:
        # Assign a new list: in-place changes to a JSON column aren't saved.
        attempt.remaining = [i for i in attempt.remaining if i != index]
    else:
        attempt.mistakes += 1
    db.session.commit()

    return jsonify({
        "correct": result.correct,
        "typo": result.typo,
        "expected": result.expected,
        "expected_audio": _audio(course, result.expected) if exercise["to"] == "target" else None,
        "remaining": len(attempt.remaining),
    })


@api.post("/attempts/<int:attempt_id>/complete")
@login_required
def complete(attempt_id):
    attempt = _own_attempt(attempt_id)
    if attempt.completed:
        return _error("This lesson is already finished.")
    if attempt.remaining:
        return _error("Some exercises are not finished yet.")

    total = len(_courses()[attempt.language].lesson(attempt.lesson_id).exercises)
    accuracy = total / (total + attempt.mistakes)
    attempt.completed = True  # committed together with the XP below
    xp = progress.record_completion(g.user.id, attempt.language, attempt.lesson_id, accuracy)

    return jsonify({
        "xp": xp,
        "accuracy": round(accuracy, 2),
        "total_xp": progress.total_xp(g.user.id),
        "streak": progress.current_streak(g.user.id),
    })


# ---- audio --------------------------------------------------------------

@api.get("/audio/<language>/<name>")
def audio_clip(language, name):
    """A pronunciation clip. Public: audio players can't send login headers,
    and the clips are course content, not user data."""
    _course_or_404(language)
    path = audio.find_clip(Path(current_app.config["CONTENT_DIR"]), language, name)
    if path is None:
        abort(404)
    # URLs carry the file's mtime (?v=...), so a long cache is safe.
    return send_file(path, max_age=60 * 60 * 24 * 30, conditional=True)
