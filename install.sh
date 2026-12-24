#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="LayoutSwitcher"
INSTALL_DIR="/Applications"
LAUNCH_AFTER=true
CONFIGURE_MACOS=false
UNIVERSAL=false

usage() {
  cat <<'EOF'
Використання: ./install.sh [опції]

Опції:
  --configure-macos   Встановити рекомендовані параметри macOS:
                        • Press 🌐 key to -> Do Nothing (AppleFnUsageType = 0)
                        • Вимкнути системну синю підказку біля курсора (TSMLanguageIndicatorEnabled = false)
  --install-dir PATH  Папка встановлення (за замовчуванням /Applications)
  --no-launch         Не запускати додаток після встановлення
  --universal         Зібрати universal binary (arm64 + x86_64)
  -h, --help          Показати цю довідку
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --configure-macos) CONFIGURE_MACOS=true; shift ;;
    --no-launch) LAUNCH_AFTER=false; shift ;;
    --universal) UNIVERSAL=true; shift ;;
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
  echo "Помилка: цей інсталятор призначений для macOS." >&2
  exit 1
fi

if ! command -v swift >/dev/null 2>&1; then
  echo "Swift не знайдено. Запускаю встановлення Xcode Command Line Tools..."
  xcode-select --install || true
  echo "Завершіть встановлення Command Line Tools та запустіть ./install.sh повторно."
  exit 1
fi

BUILD_ARGS=()
if [[ "$UNIVERSAL" == true ]]; then
  BUILD_ARGS+=(--universal)
fi

"$ROOT_DIR/scripts/build-app.sh" ${BUILD_ARGS[@]+"${BUILD_ARGS[@]}"}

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

echo "==> Встановлення в $TARGET_APP..."
rm -rf "$TARGET_APP"
cp -R "$ROOT_DIR/build/$APP_NAME.app" "$TARGET_APP"
xattr -dr com.apple.quarantine "$TARGET_APP" 2>/dev/null || true
tccutil reset Accessibility "dev.sergiivdovareize.layout-switcher" >/dev/null 2>&1 || true

if [[ "$CONFIGURE_MACOS" == true ]]; then
  echo "==> Застосовую рекомендовані налаштування macOS..."
  defaults write com.apple.HIToolbox AppleFnUsageType -int 0
  defaults write kCFPreferencesAnyApplication TSMLanguageIndicatorEnabled -bool false
  killall cfprefsd >/dev/null 2>&1 || true
  killall -9 CursorUIViewService >/dev/null 2>&1 || true
  echo "    • Клавіша 🌐 (Globe/Fn) -> Do Nothing"
  echo "    • Системний індикатор біля курсора -> Вимкнено (застосується для нових вікон / після перелогіну)"
fi

if [[ "$LAUNCH_AFTER" == true ]]; then
  echo "==> Запускаю $APP_NAME..."
  open "$TARGET_APP"
fi

cat <<EOF

Готово! $APP_NAME встановлено в:
  $TARGET_APP

Перший запуск — що потрібно зробити 1 раз:
  1. Надайте дозвіл Accessibility:
     System Settings -> Privacy & Security -> Accessibility -> увімкніть LayoutSwitcher
  2. Щоб кнопка 🌐 не відкривала системне вікно вибору мови:
     System Settings -> Keyboard -> Press 🌐 key to -> Do Nothing
     (або натисніть «Вимкнути» прямо в меню додатку в секції діагностики,
      або перезапустіть інсталятор із прапорцем: ./install.sh --configure-macos)
  3. За бажанням вимкніть дублюючі системні шорткати в:
     System Settings -> Keyboard -> Keyboard Shortcuts -> Input Sources
EOF
