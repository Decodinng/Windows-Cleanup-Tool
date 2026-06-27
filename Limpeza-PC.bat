@echo off
REM Roda a limpeza DE VERDADE. Pede privilegios de Administrador.
REM Se nao estiver como admin, reabre elevado automaticamente.
net session >nul 2>&1
if %errorlevel% neq 0 (
    powershell -NoProfile -Command "Start-Process -Verb RunAs cmd -ArgumentList '/c','\"%~f0\"'"
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Limpeza-PC.ps1"
echo.
pause
