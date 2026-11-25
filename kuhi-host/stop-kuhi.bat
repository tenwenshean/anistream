@echo off
rem Stops the kuhi API, its tunnel and the address publisher.
taskkill /fi "WINDOWTITLE eq kuhi API*" /t /f >nul 2>&1
taskkill /fi "WINDOWTITLE eq kuhi tunnel*" /t /f >nul 2>&1
taskkill /fi "WINDOWTITLE eq kuhi address publisher*" /t /f >nul 2>&1
for /f "tokens=5" %%p in ('netstat -ano ^| findstr "127.0.0.1:8000 .*LISTENING"') do taskkill /pid %%p /t /f >nul 2>&1
taskkill /im cloudflared.exe /f >nul 2>&1
wmic process where "commandline like '%%publish-tunnel-url.ps1%%' and name='powershell.exe'" call terminate >nul 2>&1
echo Stopped.
timeout /t 3 >nul
