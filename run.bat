@echo off
rem Starts the API, plus the Flutter web app if it has been built.
cd /d "%~dp0"
..\.venv\Scripts\python run.py
