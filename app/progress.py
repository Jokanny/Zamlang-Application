"""XP, streaks and lesson unlocking."""

from __future__ import annotations

from datetime import date, datetime, timedelta

from sqlalchemy import func, select

from .content import Course
from .db import LessonProgress, XpEvent, db

LESSON_XP = 10
PERFECT_BONUS_XP = 5


def completed_lesson_ids(user_id: int, language: str) -> set[str]:
    rows = db.session.scalars(
        select(LessonProgress.lesson_id).where(
            LessonProgress.user_id == user_id, LessonProgress.language == language
        )
    )
    return set(rows)


def is_unlocked(course: Course, lesson_id: str, completed: set[str]) -> bool:
    """Lessons open in order: the first one, then each after its predecessor."""
    previous = course.previous_lesson_id(lesson_id)
    return previous is None or previous in completed or lesson_id in completed


def total_xp(user_id: int) -> int:
    # MySQL returns SUM() as a Decimal, which JSON would turn into a string.
    return int(db.session.scalar(
        select(func.coalesce(func.sum(XpEvent.xp), 0)).where(XpEvent.user_id == user_id)
    ))


def current_streak(user_id: int, today: date | None = None) -> int:
    """Consecutive days with at least one finished lesson, ending today, or
    yesterday if the learner hasn't practised yet today."""
    today = today or date.today()
    stamps = db.session.scalars(
        select(XpEvent.created_at).where(
            XpEvent.user_id == user_id,
            XpEvent.created_at >= datetime.combine(today - timedelta(days=366), datetime.min.time()),
        )
    )
    days = {stamp.date() for stamp in stamps}
    day = today if today in days else today - timedelta(days=1)
    streak = 0
    while day in days:
        streak += 1
        day -= timedelta(days=1)
    return streak


def record_completion(user_id: int, language: str, lesson_id: str, accuracy: float) -> int:
    """Store a finished lesson and return the XP it earned."""
    xp = LESSON_XP + (PERFECT_BONUS_XP if accuracy >= 1.0 else 0)
    now = datetime.now()

    row = db.session.scalar(
        select(LessonProgress).where(
            LessonProgress.user_id == user_id,
            LessonProgress.language == language,
            LessonProgress.lesson_id == lesson_id,
        )
    )
    if row is None:
        row = LessonProgress(user_id=user_id, language=language, lesson_id=lesson_id)
        db.session.add(row)
    row.times_completed = (row.times_completed or 0) + 1
    row.best_accuracy = max(row.best_accuracy or 0.0, accuracy)
    row.last_completed_at = now

    db.session.add(XpEvent(user_id=user_id, language=language, lesson_id=lesson_id, xp=xp, created_at=now))
    db.session.commit()
    return xp
