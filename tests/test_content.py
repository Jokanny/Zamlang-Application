import json
from pathlib import Path

import pytest

from app.content import ContentError, load_all_courses, load_course

CONTENT = Path(__file__).resolve().parent.parent / "content"


def test_shipped_courses_load_and_validate():
    courses = load_all_courses(CONTENT)
    assert {"bemba", "nyanja"} <= set(courses)
    for course in courses.values():
        # Planned languages are listed with no lessons; every other course has some.
        assert bool(course.lessons) != course.coming_soon, course.language
    assert {"tonga", "lozi", "kaonde", "lunda", "luvale", "tumbuka", "lala_bisa", "nsenga"} <= {
        c.language for c in courses.values() if c.coming_soon}


def _write_course(tmp_path: Path, exercise: dict) -> Path:
    course_dir = tmp_path / "test"
    (course_dir / "units").mkdir(parents=True)
    (course_dir / "course.json").write_text(json.dumps(
        {"language": "test", "name": "Test", "units": ["u.json"]}))
    (course_dir / "units" / "u.json").write_text(json.dumps(
        {"title": "U", "lessons": [{"id": "l1", "title": "L", "exercises": [exercise]}]}))
    return course_dir


@pytest.mark.parametrize("exercise", [
    {"type": "multiple_choice", "to": "en", "prompt": "Ee", "options": ["No"], "answer": "Yes"},
    {"type": "word_bank", "to": "target", "prompt": "x", "tiles": ["Ee"], "answer": "Ee natotela"},
    {"type": "word_bank", "to": "target", "prompt": "x", "tiles": ["bwino"], "answer": "bwino bwino"},
    {"type": "translate", "to": "en", "prompt": "Ee", "answers": []},
    {"type": "translate", "to": "bemba", "prompt": "Ee", "answers": ["Yes"]},
    {"type": "listen", "to": "en", "prompt": "Ee"},
])
def test_invalid_exercises_are_rejected(tmp_path, exercise):
    with pytest.raises(ContentError):
        load_course(_write_course(tmp_path, exercise))


def _write_meta(tmp_path: Path, meta: dict) -> Path:
    course_dir = tmp_path / meta["language"]
    course_dir.mkdir()
    (course_dir / "course.json").write_text(json.dumps(meta))
    return course_dir


def test_coming_soon_course_needs_no_lessons(tmp_path):
    course = load_course(_write_meta(tmp_path, {"language": "x", "name": "X", "status": "coming_soon", "units": []}))
    assert course.coming_soon and course.lessons == []


def test_course_without_lessons_must_be_marked_coming_soon(tmp_path):
    with pytest.raises(ContentError, match="coming_soon"):
        load_course(_write_meta(tmp_path, {"language": "x", "name": "X", "units": []}))
