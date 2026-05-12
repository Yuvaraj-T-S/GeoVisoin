@echo off
REM ═══════════════════════════════════════════════════════════════════
REM  setup.bat — First-time environment setup
REM ═══════════════════════════════════════════════════════════════════
REM
REM  Run this ONCE after installing Microsoft C++ Build Tools.
REM  It creates a virtual environment and installs all dependencies.
REM

echo.
echo  [SETUP] Creating virtual environment...
py -m venv venv

echo  [SETUP] Installing dependencies (this may take several minutes)...
venv\Scripts\pip install flask insightface onnxruntime-gpu opencv-python numpy Pillow

echo.
echo  [SETUP] Done! Run 'run.bat' to start the server.
pause
