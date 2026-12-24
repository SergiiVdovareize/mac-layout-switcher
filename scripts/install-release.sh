#!/usr/bin/env bash
set -euo pipefail

REPO="SergiiVdovareize/mac-layout-switcher"
APP_NAME="LayoutSwitcher"
ASSET_NAME="LayoutSwitcher.zip"
INSTALL_DIR="/Applications"
TAG=""
CONFIGURE_MACOS=false
LAUNCH_AFTER=true

usage() {
  cat <<'EOF'
Встановлення LayoutSwitcher з GitHub Releases без клонування репозиторію.

Використання:
  install-release.sh [опції]

Опції:
  --tag VERSION       Конкретний тег релізу (за замовчуванням — останній реліз)
  --configure-macos   Встановити рекомендовані параметри macOS (🌐 -> Do Nothing, вимкнути підказку біля курсора)
  --install-dir PATH  Папка встановлення (за замовчуванням /Applications)
  --no-launch         Не запускати додаток після встановлення
  -h, --help          Показати довідку
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --tag)
      TAG="${2:?Вкажіть версію тегу після --tag}"
      shift 2
      ;;
    --configure-macos) CONFIGURE_MACOS=true; shift ;;
    --no-launch) LAUNCH_AFTER=false; shift ;;
    --install-dir)
      INSTALL_DIR="${2:?Вкажіть шлях після --install-dir}"
      shift 2
      ;;
    -h|--help) usage; exit 0 ;;
    *)
      echo "Невідома опція: $1" >&2
      usage
      exit 1
      ;;
  esac
done

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "Помилка: цей інсталятор призначений лише для macOS." >&2
  exit 1
fi

if ! command -v gh >/dev/null 2>&1; then
  echo "Помилка: потрібна утиліта GitHub CLI (gh), оскільки репозиторій приватний." >&2
  echo "Встановіть її через Homebrew: brew install gh && gh auth login" >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

echo "==> Завантаження $ASSET_NAME з $REPO${TAG:+ ($TAG)}..."
if [[ -n "$TAG" ]]; then
  gh release download "$TAG" -R "$REPO" -p "$ASSET_NAME" -D "$TMP_DIR"
else
  gh release download -R "$REPO" -p "$ASSET_NAME" -D "$TMP_DIR"
fi

if [[ ! -w "$INSTALL_DIR" ]]; then
  echo "==> Немає прав запису в $INSTALL_DIR, встановлюю в $HOME/Applications..."
  INSTALL_DIR="$HOME/Applications"
  mkdir -p "$INSTALL_DIR"
fi

TARGET_APP="$INSTALL_DIR/$APP_NAME.app"

if pgrep -x "$APP_NAME" >/dev/null 2>&1; then
  echo "==> Зупиняю попередній екземпляр $APP_NAME..."
  pkill -x "$APP_NAME" || true
  sleep 0.5
fi

echo "==> Розпакування у $INSTALL_DIR..."
rm -rf "$TARGET_APP"
ditto -x -k "$TMP_DIR/$ASSET_NAME" "$INSTALL_DIR"
xattr -dr com.apple.quarantine "$TARGET_APP" 2>/dev/null || true

# Ad-hoc signed updates change the binary cdhash, which leaves macOS TCC pointing at the old binary.
# Resetting Accessibility ensures macOS prompts cleanly instead of showing a stale ON toggle.
tccutil reset Accessibility "dev.sergiivdovareize.layout-switcher" >/dev/null 2>&1 || true

if [[ "$CONFIGURE_MACOS" == true ]]; then
  echo "==> Застосовую рекомендовані налаштування macOS..."
  defaults write com.apple.HIToolbox AppleFnUsageType -int 0
  defaults write kCFPreferencesAnyApplication TSMLanguageIndicatorEnabled -bool false
  killall cfprefsd >/dev/null 2>&1 || true
  killall -9 CursorUIViewService >/dev/null 2>&1 || true
  echo "    • Клавіша 🌐 (Globe/Fn) -> Do Nothing"
  echo "    • Системний індикатор біля курсора -> Вимкнено"
fi

if [[ "$LAUNCH_AFTER" == true ]]; then
  echo "==> Запускаю $APP_NAME..."
  open "$TARGET_APP"
fi

cat <<EOF

Готово! $APP_NAME встановлено в $TARGET_APP
Переконайтесь, що надано дозвіл Accessibility:
  System Settings -> Privacy & Security -> Accessibility -> LayoutSwitcher
EOF
