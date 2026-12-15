@echo off
setlocal
set "PYTHONUTF8=1"
if defined BNW_PYTHON goto run
set "BNW_PYTHON=%~dp0..\.verification\validation-v100\py\Scripts\python.exe"
if exist "%BNW_PYTHON%" goto run
for /f "delims=" %%D in ('git -C "%~dp0." rev-parse --path-format^=absolute --git-common-dir') do set "BNW_PYTHON=%%D\..\..\.verification\validation-v100\py\Scripts\python.exe"
if exist "%BNW_PYTHON%" goto run
set "BNW_PYTHON=python"
where py >nul 2>&1
if not errorlevel 1 set "BNW_PYTHON=py"
:run
"%BNW_PYTHON%" -B "%~dp0outils\studio\bnw.py" %*
exit /b %errorlevel%
