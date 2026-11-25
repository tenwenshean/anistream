@echo off
rem Starts the kuhi API, a Cloudflare tunnel to it, and the script that tells
rem the website the tunnel's address, in minimized windows.
rem Their output goes to the logs folder instead of the window: a click inside
rem a console window pauses whatever is writing to it, which froze kuhi.
rem Stop everything with stop-kuhi.bat.
cd /d "%~dp0"
if not exist logs mkdir logs
start "kuhi API" /min cmd /c "py -3.11 -m uvicorn api:app --port 8000 > logs\kuhi.log 2>&1"
timeout /t 3 /nobreak >nul
start "kuhi tunnel" /min cmd /c ""%USERPROFILE%\cloudflared\cloudflared.exe" tunnel --no-autoupdate --metrics 127.0.0.1:20241 --url http://127.0.0.1:8000 > logs\tunnel.log 2>&1"
start "kuhi address publisher" /min cmd /c "powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0publish-tunnel-url.ps1" > logs\publisher.log 2>&1"
echo Started. Logs are in %~dp0logs
timeout /t 5 >nul
