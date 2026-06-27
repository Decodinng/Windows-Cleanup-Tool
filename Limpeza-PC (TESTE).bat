@echo off
REM Roda a limpeza em MODO SIMULACAO (-WhatIf): nada e apagado.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Limpeza-PC.ps1" -WhatIf
echo.
pause
