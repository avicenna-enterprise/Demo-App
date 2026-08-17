#!/usr/bin/env bash
# Idempotent Cloud Agent setup for the Netag Android app.
# Installs the Android SDK components required by the Gradle build, points the
# build at that SDK, and warms the dependency/build cache so the first agent
# build is fast. Safe to run repeatedly.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$HOME/android-sdk}"

# Pinned Android command-line tools revision (SDK "cmdline-tools;latest").
CMDLINE_TOOLS_VERSION="11076708"
# SDK components required by app/build.gradle.kts (compileSdk/targetSdk 35).
SDK_PACKAGES=("platform-tools" "platforms;android-35" "build-tools;35.0.0")

install_cmdline_tools() {
  if [ -x "$ANDROID_SDK_ROOT/cmdline-tools/latest/bin/sdkmanager" ]; then
    return
  fi
  echo "Installing Android command-line tools..."
  mkdir -p "$ANDROID_SDK_ROOT/cmdline-tools"
  local tmp
  tmp="$(mktemp -d)"
  curl -fsSL -o "$tmp/cmdline-tools.zip" \
    "https://dl.google.com/android/repository/commandlinetools-linux-${CMDLINE_TOOLS_VERSION}_latest.zip"
  unzip -q -o "$tmp/cmdline-tools.zip" -d "$tmp/extract"
  rm -rf "$ANDROID_SDK_ROOT/cmdline-tools/latest"
  mv "$tmp/extract/cmdline-tools" "$ANDROID_SDK_ROOT/cmdline-tools/latest"
  rm -rf "$tmp"
}

install_cmdline_tools

export ANDROID_SDK_ROOT
export ANDROID_HOME="$ANDROID_SDK_ROOT"
export PATH="$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$ANDROID_SDK_ROOT/platform-tools:$PATH"

# Accept licenses and install/update the required SDK packages (idempotent).
yes | sdkmanager --licenses >/dev/null 2>&1 || true
sdkmanager --install "${SDK_PACKAGES[@]}" >/dev/null

# Gradle resolves the SDK path from local.properties (git-ignored, machine-specific).
echo "sdk.dir=$ANDROID_SDK_ROOT" > "$REPO_ROOT/local.properties"

# Warm the Gradle wrapper distribution and dependency cache so the first agent
# build does not have to download everything.
cd "$REPO_ROOT"
./gradlew --no-daemon assembleDebug

echo "Android environment setup complete."
