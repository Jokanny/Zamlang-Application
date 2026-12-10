"""Answer checking that forgives what a teacher would forgive.

Case, punctuation and extra spaces never matter. Spelling variants listed in
the course (e.g. Bemba "ch" vs "c") are treated as equal. A small typo in a
longer answer is accepted but flagged, so the learner sees the right spelling.
"""

from __future__ import annotations

import re
import unicodedata
from dataclasses import dataclass
from difflib import SequenceMatcher

# Answers at least this similar (after normalising) count as a typo, not a mistake.
TYPO_RATIO = 0.85
# Short answers ("ee", "awe") must be exact: one letter changes the word.
TYPO_MIN_LENGTH = 5


@dataclass
class Grade:
    correct: bool
    typo: bool
    expected: str


def normalise(text: str, folds: list[tuple[str, str]] = ()) -> str:
    text = unicodedata.normalize("NFKD", text)
    text = "".join(c for c in text if not unicodedata.combining(c))
    text = text.lower().replace("’", "'")
    text = re.sub(r"[^\w\s']", " ", text)
    text = re.sub(r"\s+", " ", text).strip()
    for variant, canonical in folds:
        text = text.replace(variant, canonical)
    return text


def grade(
    response: str,
    accepted: list[str],
    folds: list[tuple[str, str]] = (),
    allow_typos: bool = True,
) -> Grade:
    """Compare a response with every accepted answer. The first accepted
    answer is the one shown to the learner as the correct form."""
    expected = accepted[0]
    given = normalise(response, folds)
    if not given:
        return Grade(False, False, expected)

    best = 0.0
    for answer in accepted:
        target = normalise(answer, folds)
        if given == target:
            return Grade(True, False, expected)
        if len(target) >= TYPO_MIN_LENGTH:
            best = max(best, SequenceMatcher(None, given, target).ratio())

    if allow_typos and best >= TYPO_RATIO:
        return Grade(True, True, expected)
    return Grade(False, False, expected)
