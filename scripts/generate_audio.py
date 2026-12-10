"""Generate placeholder pronunciation clips and the recordings checklist.

For every Bemba/Nyanja word and sentence in the lessons, this writes
content/<language>/audio/generated/<clip>.wav using Meta's MMS-TTS voice named
by "tts_model" in the course's course.json. Clips that already exist are kept
unless --force is given; texts that already have a native recording are skipped.

It also writes content/<language>/audio/recordings.csv: one row per clip with
the file name a native speaker's recording should be saved as (in
audio/recorded/) and whether that recording exists yet.

MMS-TTS voices are licensed CC-BY-NC 4.0: fine for development and
non-commercial use. Replace them with native recordings before a paid launch.

Usage (needs requirements-audio.txt):
    ..\\.venv\\Scripts\\python scripts\\generate_audio.py                 all courses
    ..\\.venv\\Scripts\\python scripts\\generate_audio.py bemba --force   one course, regenerate
"""

from __future__ import annotations

import argparse
import csv
import json
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from app.audio import audio_dir, clip_name, find_clip, target_texts  # noqa: E402
from app.content import load_all_courses  # noqa: E402

CONTENT = ROOT / "content"
LEAD_SILENCE_S = 0.15  # some browsers clip the first few ms of a sound


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("languages", nargs="*", help="courses to process (default: all)")
    parser.add_argument("--force", action="store_true", help="regenerate clips that already exist")
    parser.add_argument("--rate", type=float, default=0.85,
                        help="speaking rate, below 1 is slower (default 0.85, easier for children)")
    parser.add_argument("--checklist-only", action="store_true", help="only rewrite recordings.csv")
    args = parser.parse_args()

    courses = load_all_courses(CONTENT)
    # By default, skip planned languages: they have no lessons to voice yet.
    for language in args.languages or [lang for lang, c in courses.items() if not c.coming_soon]:
        if language not in courses:
            sys.exit(f"Unknown course {language!r}. Courses: {', '.join(courses)}")
        texts = target_texts(courses[language])
        if not args.checklist_only:
            generate(language, texts, force=args.force, rate=args.rate)
        write_checklist(language, texts)


def generate(language: str, texts: list[str], *, force: bool, rate: float) -> None:
    out_dir = audio_dir(CONTENT, language) / "generated"
    out_dir.mkdir(parents=True, exist_ok=True)
    todo = []
    for text in texts:
        name = clip_name(text)
        current = find_clip(CONTENT, language, name)
        if current is not None and current.parent.name == "recorded":
            continue  # a native recording is used instead
        if current is None or force:
            todo.append((name, text))
    print(f"{language}: {len(texts)} clips needed, {len(todo)} to generate")
    if not todo:
        return

    model_id = json.loads((CONTENT / language / "course.json").read_text(encoding="utf-8")).get("tts_model")
    if not model_id:
        print(f"  skipped: no \"tts_model\" in {language}/course.json")
        return

    import numpy as np
    import torch
    from transformers import AutoTokenizer, VitsModel

    print(f"  loading {model_id} (downloaded once, then cached)")
    tokenizer = AutoTokenizer.from_pretrained(model_id)
    model = VitsModel.from_pretrained(model_id).eval()
    model.speaking_rate = rate
    sample_rate = model.config.sampling_rate

    for name, text in todo:
        # MMS voices were trained on lowercase text without punctuation.
        spoken = " ".join(name.replace("_", " ").split())
        inputs = tokenizer(spoken, return_tensors="pt")
        if inputs["input_ids"].shape[-1] == 0:
            print(f"  ! {text!r}: no characters the voice can read, skipped")
            continue
        torch.manual_seed(0)  # the voice is slightly random; keep clips reproducible
        with torch.no_grad():
            samples = model(**inputs).waveform[0].numpy()
        peak = float(np.abs(samples).max()) or 1.0
        samples = samples / peak * 0.9
        samples = np.concatenate([np.zeros(int(sample_rate * LEAD_SILENCE_S), dtype=samples.dtype), samples])
        _write_wav(out_dir / f"{name}.wav", (samples * 32767).astype("<i2").tobytes(), sample_rate)
        print(f"  + {name}.wav  ({text})")


def _write_wav(path: Path, pcm16: bytes, sample_rate: int) -> None:
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(sample_rate)
        f.writeframes(pcm16)


def write_checklist(language: str, texts: list[str]) -> None:
    path = audio_dir(CONTENT, language) / "recordings.csv"
    path.parent.mkdir(parents=True, exist_ok=True)
    recorded = 0
    with path.open("w", newline="", encoding="utf-8-sig") as f:  # BOM so Excel reads UTF-8
        writer = csv.writer(f)
        writer.writerow(["text", "save_recording_as", "status"])
        for text in texts:
            name = clip_name(text)
            clip = find_clip(CONTENT, language, name)
            if clip is not None and clip.parent.name == "recorded":
                status = "recorded"
                recorded += 1
            else:
                status = "placeholder voice" if clip is not None else "no audio"
            writer.writerow([text, f"recorded/{name}.mp3", status])
    print(f"  checklist: {path.relative_to(ROOT)} ({recorded}/{len(texts)} recorded by native speakers)")


if __name__ == "__main__":
    main()
