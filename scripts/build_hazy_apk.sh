#!/usr/bin/env bash
# ==============================================================================
# hazy_mobile ABI-Split Release APK Builder & Debug-Symbol Evacuation Script
# ==============================================================================
#
# What this script does:
#   1. Extracts `version:` from pubspec.yaml automatically (e.g. 0.2.5+4).
#   2. Builds release APKs split per ABI (--split-per-abi) and evacuates Dart
#      debug symbols (--split-debug-info) OUTSIDE the repository to:
#        ~/.local/share/flutter-symbols/hazy_mobile/<version>
#   3. Copies R8 mapping.txt (if generated) to the same symbol directory.
#   4. Copies the built ABI APKs into dist/hazy_mobile-<version>/ and generates
#      SHA256SUMS + verifies checksums.
#
# Why symbols are stored outside the repo:
#   - `flutter clean` deletes `build/` and would wipe any symbols stored there.
#   - Keeping symbols at ~/.local/share/flutter-symbols/hazy_mobile/<version>
#     preserves them across `flutter clean` and git clean.
#   - To symbolicate a release crash stack trace later:
#       flutter symbolize -i stacktrace.txt \
#         -d "$HOME/.local/share/flutter-symbols/hazy_mobile/<version>/app.android-arm64.symbols"
#
# Notes on --obfuscate:
#   - Pass `--obfuscate` to enable Dart symbol obfuscation.
#   - Always bump `version:` (or at least the `+build` number) in pubspec.yaml
#     before each release so new symbols do not overwrite previous releases.
#   - Archive the entire symbol directory (all ABI `.symbols` + `mapping.txt`)
#     together with the released APKs; without the exact matching symbols,
#     obfuscated crash reports cannot be decoded.
#   - Avoid relying on `runtimeType.toString()` or reflection on Dart names
#     when `--obfuscate` is enabled.
#
# Usage:
#   scripts/build_hazy_apk.sh [--obfuscate] [--dist-dir <dir>] [--symbol-base-dir <dir>] [-- <extra flutter args>]
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
PUBSPEC_PATH="$REPO_ROOT/pubspec.yaml"

if [[ ! -f "$PUBSPEC_PATH" ]]; then
  echo "Error: pubspec.yaml not found at $PUBSPEC_PATH" >&2
  exit 1
fi

VERSION="$(awk -F': *' '/^version:[[:space:]]*/ { gsub(/\r/, "", $2); gsub(/[[:space:]]+$/, "", $2); print $2; exit }' "$PUBSPEC_PATH")"
if [[ -z "$VERSION" ]]; then
  echo "Error: could not extract version from $PUBSPEC_PATH" >&2
  exit 1
fi

OBFUSCATE=false
DIST_DIR="$REPO_ROOT/dist/hazy_mobile-$VERSION"
SYMBOL_BASE_DIR="$HOME/.local/share/flutter-symbols/hazy_mobile"
EXTRA_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --obfuscate)
      OBFUSCATE=true
      shift
      ;;
    --dist-dir)
      DIST_DIR="$2"
      shift 2
      ;;
    --symbol-base-dir)
      SYMBOL_BASE_DIR="$2"
      shift 2
      ;;
    --)
      shift
      EXTRA_ARGS+=("$@")
      break
      ;;
    -h|--help)
      sed -n '2,36p' "$0"
      exit 0
      ;;
    *)
      EXTRA_ARGS+=("$1")
      shift
      ;;
  esac
done

# Auto-detect Android SDK if not already exported.
if [[ -z "${ANDROID_HOME:-}" && -z "${ANDROID_SDK_ROOT:-}" ]]; then
  if [[ -d "$HOME/Android/Sdk" ]]; then
    export ANDROID_HOME="$HOME/Android/Sdk"
    export ANDROID_SDK_ROOT="$HOME/Android/Sdk"
  elif [[ -d "$HOME/Library/Android/sdk" ]]; then
    export ANDROID_HOME="$HOME/Library/Android/sdk"
    export ANDROID_SDK_ROOT="$HOME/Library/Android/sdk"
  elif [[ -n "${LOCALAPPDATA:-}" && -d "${LOCALAPPDATA}/Android/sdk" ]]; then
    export ANDROID_HOME="${LOCALAPPDATA}/Android/sdk"
    export ANDROID_SDK_ROOT="${LOCALAPPDATA}/Android/sdk"
  fi
fi

SYMBOL_DIR="$SYMBOL_BASE_DIR/$VERSION"
mkdir -p "$SYMBOL_DIR" "$DIST_DIR"

# On Windows/Git Bash, convert POSIX path to mixed Windows path for flutter.bat.
FLUTTER_SYMBOL_DIR="$SYMBOL_DIR"
if command -v cygpath >/dev/null 2>&1; then
  FLUTTER_SYMBOL_DIR="$(cygpath -m "$SYMBOL_DIR")"
fi

BUILD_CMD=(
  flutter build apk --release --split-per-abi
  "--split-debug-info=$FLUTTER_SYMBOL_DIR"
)
if [[ "$OBFUSCATE" == true ]]; then
  BUILD_CMD+=(--obfuscate)
fi
if [[ ${#EXTRA_ARGS[@]} -gt 0 ]]; then
  BUILD_CMD+=("${EXTRA_ARGS[@]}")
fi

echo "=== Building hazy_mobile $VERSION ==="
echo "Symbol dir : $SYMBOL_DIR"
echo "Dist dir   : $DIST_DIR"
echo "Obfuscate  : $OBFUSCATE"

cd "$REPO_ROOT"
"${BUILD_CMD[@]}"

APK_DIR="$REPO_ROOT/build/app/outputs/flutter-apk"
shopt -s nullglob
APKS=("$APK_DIR"/app-*-release.apk)
shopt -u nullglob

if [[ ${#APKS[@]} -eq 0 ]]; then
  echo "Error: no split-per-abi release APKs found in $APK_DIR" >&2
  exit 1
fi

for apk in "${APKS[@]}"; do
  cp -f "$apk" "$DIST_DIR/"
done

R8_MAPPING="$REPO_ROOT/build/app/outputs/mapping/release/mapping.txt"
if [[ -f "$R8_MAPPING" ]]; then
  cp -f "$R8_MAPPING" "$SYMBOL_DIR/mapping.txt"
fi

cd "$DIST_DIR"
if command -v sha256sum >/dev/null 2>&1; then
  sha256sum app-*-release.apk > SHA256SUMS
  sha256sum -c SHA256SUMS
elif command -v shasum >/dev/null 2>&1; then
  shasum -a 256 app-*-release.apk > SHA256SUMS
  shasum -a 256 -c SHA256SUMS
else
  echo "Warning: neither sha256sum nor shasum found; skipping SHA256SUMS" >&2
fi

echo "=== Build & packaging complete ==="
ls -lh "$DIST_DIR"
ls -lh "$SYMBOL_DIR"
