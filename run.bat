@echo off
REM ═══════════════════════════════════════════════════════════════════
REM  run.bat — One-click launcher for the InsightFace Recognition App
REM ═══════════════════════════════════════════════════════════════════
REM
REM  This script activates the Python virtual environment and starts
REM  the Flask server. Open http://localhost:5000 in your browser.
REM
REM  PREREQUISITES (run once before using this script):
REM    1. Install Microsoft C++ Build Tools (free):
REM       https://visualstudio.microsoft.com/visual-cpp-build-tools/
REM       Select: "Desktop development with C++"
REM    2. Run setup.bat to install Python packages
REM

echo.
echo  ┌─────────────────────────────────────────────────┐
echo  │      FaceID System — InsightFace + Flask        │
echo  └─────────────────────────────────────────────────┘
echo.

REM Activate the virtual environment
call venv\Scripts\activate.bat

REM Initialise database and start the server
echo  [INFO] Starting Flask server on http://localhost:5000
echo  [INFO] Press Ctrl+C to stop.
echo.
python app.py
