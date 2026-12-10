"""Load and validate course content from content/<language>/.

Layout:
    content/<language>/course.json        language metadata + ordered unit files
    content/<language>/units/*.json       one unit: title + ordered lessons

Lesson content is data, not code: adding a lesson or a whole language means
adding JSON files. Everything is validated at startup.

A language that is planned but has no lessons yet has "status": "coming_soon"
and an empty "units" list. The app lists it as coming soon; to launch it, add
its unit files and change the status (e.g. to "draft: needs review ...").
"""

from __future__ import annotations

import json
from dataclasses import dataclass, field
from pathlib import Path

EXERCISE_TYPES = {"multiple_choice", "translate", "word_bank"}


class ContentError(ValueError):
    pass


@dataclass
class Lesson:
    id: str
    title: str
    unit_title: str
    words: list[dict]
    exercises: list[dict]


@dataclass
class Course:
    language: str
    name: str
    native_name: str
    status: str
    # Spelling variants treated as equal when grading, e.g. [["ch", "c"]].
    spelling_folds: list[tuple[str, str]]
    units: list[dict] = field(default_factory=list)  # {"title", "lessons": [Lesson]}

    @property
    def coming_soon(self) -> bool:
        return self.status == "coming_soon"

    @property
    def lessons(self) -> list[Lesson]:
        return [lesson for unit in self.units for lesson in unit["lessons"]]

    def lesson(self, lesson_id: str) -> Lesson | None:
        return next((l for l in self.lessons if l.id == lesson_id), None)

    def previous_lesson_id(self, lesson_id: str) -> str | None:
        ids = [l.id for l in self.lessons]
        i = ids.index(lesson_id)
        return ids[i - 1] if i > 0 else None


def load_all_courses(content_dir: Path) -> dict[str, Course]:
    courses = {}
    for course_file in sorted(content_dir.glob("*/course.json")):
        course = load_course(course_file.parent)
        courses[course.language] = course
    if not courses:
        raise ContentError(f"No courses found under {content_dir}")
    return courses


def load_course(course_dir: Path) -> Course:
    meta = _read_json(course_dir / "course.json")
    course = Course(
        language=meta["language"],
        name=meta["name"],
        native_name=meta.get("native_name", meta["name"]),
        status=meta.get("status", "draft"),
        spelling_folds=[tuple(pair) for pair in meta.get("spelling_folds", [])],
    )
    seen: set[str] = set()
    for unit_name in meta.get("units", []):
        unit = _read_json(course_dir / "units" / unit_name)
        lessons = []
        for raw in unit["lessons"]:
            lesson = Lesson(
                id=raw["id"],
                title=raw["title"],
                unit_title=unit["title"],
                words=raw.get("words", []),
                exercises=raw["exercises"],
            )
            where = f"{course.language}/{unit_name}/{lesson.id}"
            if lesson.id in seen:
                raise ContentError(f"{where}: duplicate lesson id")
            seen.add(lesson.id)
            _validate_lesson(lesson, where)
            lessons.append(lesson)
        course.units.append({"title": unit["title"], "lessons": lessons})
    if course.coming_soon and course.lessons:
        raise ContentError(f"{course.language}: a coming_soon course must not have lessons yet")
    if not course.coming_soon and not course.lessons:
        raise ContentError(f"{course.language}: course has no lessons (use \"status\": \"coming_soon\")")
    return course


def _validate_lesson(lesson: Lesson, where: str) -> None:
    if not lesson.exercises:
        raise ContentError(f"{where}: lesson has no exercises")
    for i, ex in enumerate(lesson.exercises):
        at = f"{where} exercise {i}"
        kind = ex.get("type")
        if kind not in EXERCISE_TYPES:
            raise ContentError(f"{at}: unknown type {kind!r}")
        if not ex.get("prompt"):
            raise ContentError(f"{at}: missing prompt")
        if ex.get("to") not in ("en", "target"):
            raise ContentError(f"{at}: 'to' must be 'en' or 'target'")
        if kind == "multiple_choice":
            if ex.get("answer") not in ex.get("options", []):
                raise ContentError(f"{at}: answer must be one of the options")
        elif kind == "translate":
            if not ex.get("answers"):
                raise ContentError(f"{at}: translate needs a non-empty 'answers' list")
        elif kind == "word_bank":
            tiles = list(ex.get("tiles", []))
            for word in ex.get("answer", "").split():
                if word not in tiles:
                    raise ContentError(f"{at}: answer word {word!r} is not in tiles")
                tiles.remove(word)


def _read_json(path: Path) -> dict:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError as e:
        raise ContentError(f"Missing content file: {path}") from e
    except json.JSONDecodeError as e:
        raise ContentError(f"Invalid JSON in {path}: {e}") from e
