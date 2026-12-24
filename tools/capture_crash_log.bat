@echo off
chcp 65001 >nul
setlocal
set ADB="D:\Dev\android-sdk\platform-tools\adb.exe"
if not exist %ADB% set ADB=adb

echo === 1. 已连接设备 ===
%ADB% devices
echo.
echo === 2. 最近崩溃堆栈（crash buffer）===
%ADB% logcat -d -b crash -t 300
echo.
echo === 3. 主日志中的心光 / AndroidRuntime ===
%ADB% logcat -d -t 800 | findstr /I "AndroidRuntime FATAL xinguang AppWidget RemoteViews"
echo.
echo 若需要实时抓日志，请执行：%ADB% logcat -c ^&^& %ADB% logcat ^| findstr /I "AndroidRuntime xinguang AppWidget"
endlocal
