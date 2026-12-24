#!/usr/bin/env bash
set -e
export PATH="/d/Dev/flutter/bin:/d/Dev/jdk-21.0.13.1+2/bin:/d/Dev/android-sdk/platform-tools:$PATH"
export JAVA_HOME="D:/Dev/jdk-21.0.13.1+2"
export ANDROID_HOME="D:/Dev/android-sdk"
export ANDROID_SDK_ROOT="D:/Dev/android-sdk"
export PUB_HOSTED_URL="https://mirrors.tuna.tsinghua.edu.cn/dart-pub"
flutter pub get --offline >/dev/null 2>&1 || true
cd "$(dirname "$0")/.."

echo "[1/2] flutter analyze"
flutter analyze
echo "[2/2] flutter test"
flutter test
echo "OK: PC regression passed"
