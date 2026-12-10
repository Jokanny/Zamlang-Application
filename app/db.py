"""Database models: learners, lesson attempts, lesson progress and XP events."""

from __future__ import annotations

from datetime import datetime

from flask_sqlalchemy import SQLAlchemy
from sqlalchemy import JSON, ForeignKey, String, UniqueConstraint
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column
from werkzeug.security import check_password_hash, generate_password_hash


class Base(DeclarativeBase):
    pass


db = SQLAlchemy(model_class=Base)


class User(db.Model):
    __tablename__ = "users"

    id: Mapped[int] = mapped_column(primary_key=True)
    username: Mapped[str] = mapped_column(String(40), unique=True)
    display_name: Mapped[str] = mapped_column(String(80))
    password_hash: Mapped[str] = mapped_column(String(255))
    created_at: Mapped[datetime] = mapped_column(default=datetime.now)

    def set_password(self, password: str) -> None:
        self.password_hash = generate_password_hash(password)

    def check_password(self, password: str) -> bool:
        return check_password_hash(self.password_hash, password)


class LessonProgress(db.Model):
    """One row per learner per lesson they have finished at least once."""

    __tablename__ = "lesson_progress"
    __table_args__ = (UniqueConstraint("user_id", "language", "lesson_id"),)

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    language: Mapped[str] = mapped_column(String(20))
    lesson_id: Mapped[str] = mapped_column(String(60))
    times_completed: Mapped[int] = mapped_column(default=0)
    best_accuracy: Mapped[float] = mapped_column(default=0.0)
    last_completed_at: Mapped[datetime] = mapped_column(default=datetime.now)


class XpEvent(db.Model):
    """XP earned for one finished lesson. Streaks are derived from these dates."""

    __tablename__ = "xp_events"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    language: Mapped[str] = mapped_column(String(20))
    lesson_id: Mapped[str] = mapped_column(String(60))
    xp: Mapped[int]
    created_at: Mapped[datetime] = mapped_column(default=datetime.now, index=True)


class LessonAttempt(db.Model):
    """A lesson in progress: which exercises still need a correct answer and
    how many mistakes have been made. Kept server-side so the app can't
    claim XP for answers it never gave."""

    __tablename__ = "lesson_attempts"

    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    language: Mapped[str] = mapped_column(String(20))
    lesson_id: Mapped[str] = mapped_column(String(60))
    remaining: Mapped[list] = mapped_column(JSON)
    mistakes: Mapped[int] = mapped_column(default=0)
    completed: Mapped[bool] = mapped_column(default=False)
    created_at: Mapped[datetime] = mapped_column(default=datetime.now)
