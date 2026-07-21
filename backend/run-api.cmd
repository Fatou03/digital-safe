@echo off
REM Libere le port 8082 (Docker + Java) puis lance l API. Preferer ceci a "mvn spring-boot:run" seul.
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run-local.ps1" %*
