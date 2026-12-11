@echo off
setlocal
title Artisan Ledger PriceSync - install
echo.
echo  Artisan Ledger PriceSync
echo  ------------------------
echo  Keeps Artisan Ledger's prices up to date from Umbral Market (umbralmarket.com/forever):
echo  every 10 minutes while WoW is running, every hour otherwise. It starts when you sign in
echo  to Windows and runs minimized in your taskbar. It only downloads prices, never code.
echo  Uninstall-PriceSync.cmd removes it.
echo.

rem PowerShell refuses every script until you allow your own (the Windows default). This allows
rem scripts on this PC for your account only; scripts from the internet still need a signature.
powershell -NoProfile -Command "if ((Get-ExecutionPolicy -Scope CurrentUser) -in 'Undefined','Restricted') { Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force; 'Allowed your own PowerShell scripts (RemoteSigned, your account only).' }"

set "STARTUP=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup"
set "LAUNCH=%STARTUP%\Artisan Ledger PriceSync.cmd"
> "%LAUNCH%" echo @start "Artisan Ledger PriceSync" /min powershell -NoProfile -File "%~dp0PriceSync.ps1"
echo  Added to Startup: %LAUNCH%

rem start it now too
start "Artisan Ledger PriceSync" /min powershell -NoProfile -File "%~dp0PriceSync.ps1"
echo  Running now (minimized). In game, /reload to load the prices.
echo.
pause
