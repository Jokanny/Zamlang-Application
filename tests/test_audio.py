import os
import shutil
from pathlib import Path

import pytest

from app import create_app, db
from app.audio import clip_name, find_clip, target_texts
from app.config import TestConfig
from app.content import load_all_courses
from conftest import signup

CONTENT = Path(__file__).resolve().parent.parent / "content"


@pytest.fixture
def content(tmp_path):
    """A copy of the shipped lessons with no audio, so tests control the clips."""
    dest = tmp_path / "content"
    shutil.copytree(CONTENT, dest, ignore=shutil.ignore_patterns("audio"))
    return dest


@pytest.fixture
def client(content, tmp_path):
    class Config(TestConfig):
        CONTENT_DIR = str(content)
        CLIENT_WEB_DIR = str(tmp_path / "no-web-build")

    app = create_app(Config)
    yield app.test_client()
    with app.app_context():
        db.drop_all()


def _clip(content: Path, kind: str, name: str, ext: str = ".wav", data: bytes = b"RIFF") -> Path:
    path = content / "bemba" / "audio" / kind / f"{name}{ext}"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return path


def test_clip_name_ignores_case_and_punctuation_but_keeps_apostrophes():
    assert clip_name("Muli shani?") == "muli_shani"
    assert clip_name("  muli   SHANI ") == "muli_shani"
    assert clip_name("Ng’ombe") == "ng'ombe"
    assert clip_name("Mwapoleni, mukwai!") == "mwapoleni_mukwai"


def test_recording_wins_over_generated_clip(content):
    assert find_clip(content, "bemba", "ee") is None
    generated = _clip(content, "generated", "ee")
    assert find_clip(content, "bemba", "ee") == generated
    recorded = _clip(content, "recorded", "ee", ".mp3")
    assert find_clip(content, "bemba", "ee") == recorded


def test_clip_lookup_rejects_paths(content):
    _clip(content, "generated", "ee")
    assert find_clip(content, "bemba", "../generated/ee") is None
    assert find_clip(content, "bemba", "") is None


def test_target_texts_cover_every_course_language_string():
    for course in load_all_courses(CONTENT).values():
        names = {clip_name(t) for t in target_texts(course)}
        for lesson in course.lessons:
            for word in lesson.words:
                assert clip_name(word["word"]) in names
            for ex in lesson.exercises:
                if ex["to"] == "en":
                    assert clip_name(ex["prompt"]) in names
                elif ex["type"] == "multiple_choice":
                    assert {clip_name(o) for o in ex["options"]} <= names
                elif ex["type"] == "translate":
                    assert clip_name(ex["answers"][0]) in names
                else:
                    assert clip_name(ex["answer"]) in names
                    assert {clip_name(t) for t in ex["tiles"]} <= names


def test_lesson_and_answers_carry_audio_urls(client, content):
    for name in ("mwapoleni", "muli_shani", "ndi_bwino", "mukwai", "mwapoleni_muli_shani", "muli", "shani"):
        _clip(content, "generated", name)
    auth = signup(client)

    start = client.post("/api/lessons/bemba/greet_hello/start", headers=auth).json
    words = {w["word"]: w["audio"] for w in start["lesson"]["words"]}
    assert words["Mwapoleni"].startswith("/api/audio/bemba/mwapoleni?v=")
    assert words["Muli shani?"].startswith("/api/audio/bemba/muli_shani?v=")

    exercises = start["exercises"]
    # English prompt, Bemba options: options have audio, the prompt does not.
    hello = next(e for e in exercises if e["prompt"] == "Hello")
    assert hello["prompt_audio"] is None
    assert set(hello["option_audio"]) == {"Mwapoleni", "Muli shani?", "Ndi bwino"}
    # Bemba prompt, English options.
    how = next(e for e in exercises if e["prompt"] == "Muli shani?")
    assert how["prompt_audio"].startswith("/api/audio/bemba/muli_shani?")
    assert "option_audio" not in how
    # Tiles without a clip (ndi, bwino) are simply left out.
    bank = next(e for e in exercises if e["type"] == "word_bank")
    assert set(bank["tile_audio"]) == {"Mwapoleni", "muli", "shani"}

    url = f"/api/attempts/{start['attempt_id']}/answer"
    wrong = client.post(url, json={"index": bank["index"], "response": "zzz"}, headers=auth).json
    assert wrong["expected_audio"].startswith("/api/audio/bemba/mwapoleni_muli_shani?")
    to_en = client.post(url, json={"index": how["index"], "response": "zzz"}, headers=auth).json
    assert to_en["expected_audio"] is None  # the expected answer is English


def test_audio_route_serves_clips_without_login(client, content):
    _clip(content, "generated", "ee", data=b"generated")
    r = client.get("/api/audio/bemba/ee?v=1")
    assert r.status_code == 200 and r.data == b"generated"
    assert "max-age" in r.headers["Cache-Control"]
    assert r.mimetype in ("audio/wav", "audio/x-wav")

    recorded = _clip(content, "recorded", "ee", ".mp3", data=b"recorded")
    assert client.get("/api/audio/bemba/ee").data == b"recorded"
    os.remove(recorded)

    assert client.get("/api/audio/bemba/awe").status_code == 404
    assert client.get("/api/audio/klingon/ee").status_code == 404
    # Only the canonical clip name is served, not a file name or variant.
    for name in ("EE", "ee.wav", "..ee"):
        assert client.get(f"/api/audio/bemba/{name}").status_code == 404, name
