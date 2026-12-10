"""Pronunciation audio for course-language text.

Every word or sentence in Bemba/Nyanja maps to one clip, named after the
text itself ("Muli shani?" -> muli_shani). Clips live next to the course:

    content/<language>/audio/recorded/<clip>.<ext>   native-speaker recordings
    content/<language>/audio/generated/<clip>.wav    machine-generated placeholders

A recording always wins over a generated clip, so recordings can replace the
placeholders one at a time just by dropping files into recorded/.
"""

from __future__ import annotations

import re
import unicodedata
from pathlib import Path

from .content import Course

RECORDED_EXTENSIONS = (".mp3", ".m4a", ".ogg", ".wav", ".webm")
_NOT_CLIP_CHARS = re.compile(r"[^\w']+")


def clip_name(text: str) -> str:
    """The clip file name (without extension) for a piece of text.

    Case and punctuation are ignored, so "Muli shani?" and "muli shani" share
    a clip. Apostrophes stay because they change the sound (ng'ombe vs ngombe).
    """
    text = unicodedata.normalize("NFC", text).replace("’", "'").lower()
    return _NOT_CLIP_CHARS.sub("_", text).strip("_'")


def audio_dir(content_dir: Path, language: str) -> Path:
    return content_dir / language / "audio"


def find_clip(content_dir: Path, language: str, name: str) -> Path | None:
    """The file to play for a clip: the recording if there is one."""
    if not name or name != clip_name(name):
        return None  # also rejects anything path-like such as "../x"
    base = audio_dir(content_dir, language)
    for ext in RECORDED_EXTENSIONS:
        path = base / "recorded" / f"{name}{ext}"
        if path.is_file():
            return path
    path = base / "generated" / f"{name}.wav"
    return path if path.is_file() else None


def clip_url(content_dir: Path, language: str, text: str) -> str | None:
    """API URL for the text's clip, or None when there is no clip yet.

    The file's modification time is part of the URL, so when a recording
    replaces a generated clip, apps fetch the new file instead of a cached one.
    """
    name = clip_name(text)
    path = find_clip(content_dir, language, name)
    if path is None:
        return None
    return f"/api/audio/{language}/{name}?v={int(path.stat().st_mtime)}"


def target_texts(course: Course) -> list[str]:
    """Every piece of course-language text a learner can see, in lesson order.

    This is the list of clips a course needs; the generator and the
    recordings checklist both use it.
    """
    seen: dict[str, str] = {}

    def add(text: str) -> None:
        name = clip_name(text)
        if name and name not in seen:
            seen[name] = text

    for lesson in course.lessons:
        for word in lesson.words:
            add(word["word"])
        for ex in lesson.exercises:
            if ex["to"] == "en":
                add(ex["prompt"])
                continue
            if ex["type"] == "multiple_choice":
                for option in ex["options"]:
                    add(option)
            elif ex["type"] == "word_bank":
                add(ex["answer"])
                for tile in ex["tiles"]:
                    add(tile)
            elif ex["type"] == "translate":
                add(ex["answers"][0])
    return list(seen.values())
