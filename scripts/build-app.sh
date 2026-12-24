#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="LayoutSwitcher"
BUNDLE_ID="dev.sergiivdovareize.layout-switcher"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
UNIVERSAL=false

for arg in "$@"; do
  case "$arg" in
    --universal) UNIVERSAL=true ;;
    *)
      echo "Невідомий аргумент: $arg" >&2
      exit 1
      ;;
  esac
done

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Помилка: збірка .app підтримується лише на macOS." >&2
  exit 1
fi

if ! command -v swift >/dev/null 2>&1; then
  echo "Помилка: Swift не знайдено. Встановіть Xcode Command Line Tools: xcode-select --install" >&2
  exit 1
fi

cd "$ROOT_DIR"

echo "==> Компіляція $APP_NAME (release)..."
if [[ "$UNIVERSAL" == true ]]; then
  swift build -c release --arch arm64 --arch x86_64
  BIN_PATH="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/$APP_NAME"
else
  swift build -c release
  BIN_PATH="$(swift build -c release --show-bin-path)/$APP_NAME"
fi

if [[ ! -x "$BIN_PATH" ]]; then
  echo "Помилка: виконуваний файл не знайдено за шляхом $BIN_PATH" >&2
  exit 1
fi

echo "==> Формування $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
printf "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"

# Inject version from APP_VERSION or current git tag (only when working tree is clean)
RESOLVED_VERSION="${APP_VERSION:-}"
if [[ -z "$RESOLVED_VERSION" ]] && command -v git >/dev/null 2>&1; then
  if [[ -z "$(git status --porcelain 2>/dev/null || true)" ]]; then
    RESOLVED_VERSION="$(git describe --tags --exact-match 2>/dev/null || true)"
    RESOLVED_VERSION="${RESOLVED_VERSION#v}"
  fi
fi
if [[ -n "$RESOLVED_VERSION" ]] && [[ -x /usr/libexec/PlistBuddy ]]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $RESOLVED_VERSION" "$APP_BUNDLE/Contents/Info.plist"
fi

# Code signing (keeps Accessibility permission more stable across rebuilds if a local cert exists)
SIGN_IDENTITY="${CODESIGN_IDENTITY:-}"
if [[ -z "$SIGN_IDENTITY" ]]; then
  if security find-identity -v -p codesigning 2>/dev/null | grep -q "LayoutSwitcher Dev"; then
    SIGN_IDENTITY="LayoutSwitcher Dev"
  fi
fi

if [[ -n "$SIGN_IDENTITY" ]]; then
  echo "==> Підпис сертифікатом '$SIGN_IDENTITY'..."
  codesign --force --deep --sign "$SIGN_IDENTITY" --identifier "$BUNDLE_ID" "$APP_BUNDLE"
else
  echo "==> Локальний ad-hoc підпис..."
  codesign --force --deep --sign - --identifier "$BUNDLE_ID" "$APP_BUNDLE"
fi

echo "==> Готово: $APP_BUNDLE"
