@echo off
REM One-click launcher: Redis (optional), live bus pipeline, API, Vite frontend.
REM Double-click from repo root, or run: Run-TransitNow.bat
REM
REM Optional environment variables (set before running, or use setx for user-level):
REM   START_REDIS=1     Run "docker compose up -d redis" from fdemo1 (needs Docker).
REM   SKIP_LIVE_BUS=1   Do not start producer + live vehicles (skip Redis pipeline).
REM   SKIP_PRODUCER=1   Passed to run_live_vehicles.bat: only Socket.IO connector.
REM
REM App: http://localhost:5173   API: http://localhost:5000 (matches tidy-up Vite proxy)

setlocal EnableExtensions
set "REPO=%~dp0"
cd /d "%REPO%"

echo.
echo === TransitNow launcher ===
echo Repo: %REPO%
echo.

if /I "%START_REDIS%"=="1" (
  echo START_REDIS=1: starting Redis container...
  pushd "%REPO%fdemo1"
  docker compose up -d redis
  popd
  if errorlevel 1 echo WARNING: docker compose failed. Start Redis manually on port 6379.
  timeout /t 4 /nobreak >nul
)

echo [1/4] Backend: venv and Python dependencies...
pushd "%REPO%fdemo1"
if not exist "venv\Scripts\python.exe" (
  echo Creating venv...
  python -m venv venv
  if errorlevel 1 (
    echo ERROR: python not found.
    popd
    pause
    exit /b 1
  )
)
call venv\Scripts\activate.bat
python -m pip install -q -r requirements.txt
popd

echo [2/4] Frontend: npm dependencies...
pushd "%REPO%tidy-up"
if not exist "node_modules" (
  call npm install
  if errorlevel 1 (
    echo ERROR: npm install failed.
    popd
    pause
    exit /b 1
  )
) else (
  echo node_modules exists; skipping npm install.
)
popd

if /I "%SKIP_LIVE_BUS%"=="1" (
  echo SKIP_LIVE_BUS=1: skipping live bus producer and Socket.IO connector.
) else (
  echo [3/4] Live bus data ^(same as run_live_vehicles.sh^): new window for pipeline...
  start "TransitNow - live bus pipeline" /D "%REPO%fdemo1\scripts" cmd /k run_live_vehicles.bat
  timeout /t 3 /nobreak >nul
)

echo [4/4] Starting API and frontend in separate windows...
start "TransitNow - API" /D "%REPO%fdemo1" cmd /k "call venv\Scripts\activate.bat && set PYTHONPATH=%CD%\src && set PORT=5000 && python start_server.py"
timeout /t 2 /nobreak >nul
start "TransitNow - Frontend" /D "%REPO%tidy-up" cmd /k "npm run dev"

echo.
echo Done. Open http://localhost:5173
echo If live buses are empty: run Redis, then re-run without SKIP_LIVE_BUS, or set START_REDIS=1 with Docker.
echo Close the titled command windows to stop each part.
echo.
pause
endlocal
