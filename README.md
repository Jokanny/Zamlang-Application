# Zamlang Learn

Duolingo-style lessons for **Bemba** and **Nyanja**: short lessons, instant feedback, XP and a daily streak.

One Flutter app runs on **Android, iOS and the web**. It talks to a Flask + MySQL API, which also serves the web build, so one address gives the whole app in any browser.

> **Content status:** the lessons in `backend/content/` are a **draft**. Every word, sentence and accepted answer must be checked by native speakers before real learners use them.

```
backend/   Flask API, MySQL models, lesson content (JSON), tests
client/    Flutter app (Android, iOS, web)
```

## Setup (Windows)

1. Start WAMP and make sure **MySQL** is running (port 3306, user `root`, empty password by default).
2. Backend:

   ```powershell
   py -3.12 -m venv .venv
   .venv\Scripts\python -m pip install -r backend\requirements.txt
   copy backend\.env.example backend\.env      # then set SECRET_KEY
   .venv\Scripts\python backend\scripts\init_db.py   # creates database `zamlang_learn` + tables
   ```

3. Web app: `cd client`, then `flutter build web`.
4. Run `backend\run.bat` and open http://localhost:5000. That serves the app and the API.

## Running the app

| Where | How |
|---|---|
| Browser (built app) | `flutter build web` in `client/`, then `backend\run.bat`, then http://localhost:5000 |
| Browser with hot reload | `backend\run.bat`, then `client\run_web_dev.bat` |
| Android emulator | `backend\run.bat`, then `flutter run` in `client/` (the app uses `http://10.0.2.2:5000`) |
| Real phone on the same Wi-Fi | Start the backend with `set HOST=0.0.0.0` first. Then `flutter run --dart-define=API_URL=http://<your PC's IP>:5000` |
| Android APK | `flutter build apk --dart-define=API_URL=https://your-server` |

Debug Android builds may use plain HTTP to reach the dev server. Release builds need the API on HTTPS.

## Tests

```powershell
cd backend;  ..\.venv\Scripts\python -m pytest      # API, grading, content (in-memory SQLite)
cd client;   flutter test                            # full lesson flow on a small phone screen, fake API
```

## API

All endpoints are under `/api` and return JSON. Everything except signup, login and audio needs `Authorization: Bearer <token>`.

| Method | Path | |
|---|---|---|
| POST | `/auth/signup` | `{username, display_name, password}` → `{token, user}` |
| POST | `/auth/login` | `{username, password}` → `{token, user}` |
| GET | `/me` | user, total XP, streak |
| GET | `/courses` | languages with lesson counts and progress |
| GET | `/courses/<lang>` | units and lessons with `done` / `unlocked` |
| POST | `/lessons/<lang>/<lesson>/start` | new attempt: words + exercises (no answers) |
| POST | `/attempts/<id>/answer` | `{index, response}` → `{correct, typo, expected, expected_audio, remaining}` |
| POST | `/attempts/<id>/complete` | records progress → `{xp, accuracy, total_xp, streak}` |
| GET | `/audio/<lang>/<clip>` | a pronunciation clip (public, no login) |

Answers are graded on the server and lesson attempts are stored in MySQL (`lesson_attempts`), so the app can't award itself XP. Tokens are signed with `SECRET_KEY` and last 30 days (`TOKEN_MAX_AGE_DAYS`).

## Writing content

```
backend/content/<language>/course.json       name, spelling_folds, ordered list of unit files
backend/content/<language>/units/NN_x.json   unit title + ordered lessons
```

Each lesson has `words` (shown before it starts) and `exercises`. Every exercise has a `prompt` and `to` (`"en"` or `"target"`):

| type | fields |
|---|---|
| `multiple_choice` | `options`, `answer` (one of the options) |
| `translate` | `answers`: every accepted answer; the first one is shown as the correction |
| `word_bank` | `tiles`, `answer` (built from the tiles) |

`spelling_folds` lists spelling variants graded as equal. Bemba uses `[["ch", "c"]]`, so *Chanda* and *Canda* both count. The backend refuses to start if a content file is invalid. No app update is needed for new lessons.

## Pronunciation audio

Every Bemba or Nyanja word and sentence a learner sees can be read aloud. The app shows a blue speaker button on new words, on prompts and next to corrections. It plays a prompt when the exercise appears, plays an option or word tile when it's tapped, and plays the correct answer after **Check**.

Each piece of text maps to one clip named after the text: *Muli shani?* → `muli_shani`. Case and punctuation are ignored; apostrophes are kept (*ng'ombe*).

```
backend/content/<language>/audio/recorded/<clip>.mp3     native-speaker recordings (.mp3 .m4a .ogg .wav .webm)
backend/content/<language>/audio/generated/<clip>.wav    machine-generated placeholders
backend/content/<language>/audio/recordings.csv          checklist: every clip a course needs
```

A recording always replaces the generated clip. No restart or app update is needed: drop the file in `recorded/` and the next lesson uses it.

**Placeholder voices.** `scripts/generate_audio.py` generates a clip for every text using Meta's MMS-TTS voices (`tts_model` in `course.json`). They run on your PC, but they sound robotic and can get tones wrong. Their licence (**CC-BY-NC 4.0**) does not allow commercial use, so every clip must be a native recording before a paid launch.

```powershell
.venv\Scripts\python -m pip install -r backend\requirements-audio.txt   # once; large (PyTorch)
cd backend
..\.venv\Scripts\python scripts\generate_audio.py           # new texts only; also rewrites recordings.csv
..\.venv\Scripts\python scripts\generate_audio.py --force   # regenerate everything
..\.venv\Scripts\python scripts\generate_audio.py --checklist-only
```

Run it after adding lessons. Texts without any clip just have no speaker button.

**Recording.** Give a native speaker `recordings.csv`. For each row, they record the text and save it under the name in `save_recording_as`. Speak slowly and clearly, and leave a short pause before the word. Run the script again (or `--checklist-only`) to update the `recorded` count.

## Roadmap

1. ~~Lessons, 3 exercise types, accounts, XP, streaks, MySQL~~ (done)
2. ~~Flutter app for Android, iOS and web~~ (done)
3. Native-speaker review of content; ~~audio playback with placeholder voices~~ (done); native recordings; listening exercises
4. Spaced-repetition review of weak words
5. AI conversation practice, grounded in approved vocabulary only
6. Pronunciation scoring, reusing the speech research in the old `zamlang/ai` project
