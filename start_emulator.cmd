@echo off
echo Launching Android Emulator (medium_phone)...
start "Android Emulator" "%LOCALAPPDATA%\Android\Sdk\emulator\emulator.exe" -avd medium_phone
echo Waiting for emulator to boot...
"%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" wait-for-device
:waitboot
for /f "delims=" %%i in ('"%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" -s emulator-5554 shell getprop sys.boot_completed 2^>nul') do set BOOT=%%i
if not "%BOOT%"=="1" (
    timeout /t 2 /nobreak >nul
    goto waitboot
)
"%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" -s emulator-5554 shell wm dismiss-keyguard
"%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe" -s emulator-5554 shell monkey -p com.example.angel -c android.intent.category.LAUNCHER 1
echo EnergyUp launched on emulator-5554!
pause
