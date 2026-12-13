@echo off
chcp 65001 >nul
cd /d "%~dp0"
set GCM_INTERACTIVE=always
echo =========================================================
echo   Push EnergyUp (main) -> https://github.com/QHungTr/Energy_up
echo =========================================================
git remote set-url origin https://github.com/QHungTr/Energy_up.git
git status -sb
echo.
echo Dang push len GitHub (neu trinh duyet hien ra, bam Sign in / Authorize)...
git push -u origin main
echo.
if %errorlevel% equ 0 (
  echo [OK] Push thanh cong len https://github.com/QHungTr/Energy_up !
) else (
  echo [LOI] Push chua thanh cong. Hay chup man hinh loi o tren gui lai minh nhe!
)
echo.
pause
