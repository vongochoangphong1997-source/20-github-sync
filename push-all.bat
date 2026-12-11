@echo off
title DAY LEN - push tat ca repo GitHub
echo === Kiem tra truoc (chua commit/push gi ca) ===
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0push-all.ps1" -DryRun
echo.
set "OK="
set /p OK=Tiep tuc commit va push cac repo tren? (Y/N):
if /i not "%OK%"=="Y" (
    echo Da huy, khong lam gi.
    echo.
    pause
    exit /b
)
set "MSG="
set /p MSG=Commit message (Enter de dung mac dinh "Auto sync <ngay gio>"):
echo.
if defined MSG (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0push-all.ps1" -Message "%MSG%"
) else (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0push-all.ps1"
)
echo.
pause
