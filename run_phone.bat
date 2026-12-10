@echo off
rem Runs the Flutter web app so a phone on the same Wi-Fi can open it.
rem Start the backend first (backend\run.bat).
cd /d "%~dp0"
flutter run -d web-server --web-hostname 0.0.0.0 --web-port 8080 --dart-define=API_URL=http://192.168.1.31:5000