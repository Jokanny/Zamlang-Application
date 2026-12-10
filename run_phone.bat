@echo off
rem Starts the API so a phone on the same Wi-Fi can reach it.
cd /d "%~dp0"
set HOST=0.0.0.0
..\.venv\Scripts\python run.py