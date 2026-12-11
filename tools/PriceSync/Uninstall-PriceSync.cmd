@echo off
title Artisan Ledger PriceSync - uninstall
set "LAUNCH=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\Artisan Ledger PriceSync.cmd"
if exist "%LAUNCH%" del "%LAUNCH%"
taskkill /fi "WINDOWTITLE eq Artisan Ledger PriceSync*" >nul 2>&1
echo.
echo  PriceSync is removed: it no longer starts with Windows and has been stopped.
echo  (WebData.lua stays in the addon folder until you delete it; the addon uses your own scans either way.)
echo.
pause
