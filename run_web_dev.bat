@echo off
rem Runs the Flutter app in Chrome with hot reload, against the local API.
rem Start the backend first (backend\run.bat).
cd /d "%~dp0"
flutter run -d chrome --dart-define=API_URL=http://localhost:5000
