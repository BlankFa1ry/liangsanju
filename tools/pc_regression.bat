@echo off
setlocal
set PATH=D:\Dev\flutter\bin;D:\Dev\jdk-21.0.13.1+2\bin;D:\Dev\android-sdk\platform-tools;%PATH%
set JAVA_HOME=D:\Dev\jdk-21.0.13.1+2
set ANDROID_HOME=D:\Dev\android-sdk
set ANDROID_SDK_ROOT=D:\Dev\android-sdk
cd /d "%~dp0.."

echo [1/2] flutter analyze
call flutter analyze
if errorlevel 1 (
  echo FAILED: static analysis
  exit /b 1
)

echo [2/2] flutter test
call flutter test
if errorlevel 1 (
  echo FAILED: regression tests
  exit /b 1
)

echo OK: PC regression passed
