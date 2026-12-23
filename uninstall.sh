#!/usr/bin/env bash
set -euo pipefail

APP_NAME="LayoutSwitcher"
BUNDLE_ID="dev.sergiivdovareize.layout-switcher"
PURGE=false

for arg in "$@"; do
  case "$arg" in
    --purge) PURGE=true ;;
    *)
      echo "Використання: ./uninstall.sh [--purge]" >&2
      exit 1
      ;;
  esac
done

if pgrep -x "$APP_NAME" >/dev/null 2>&1; then
  echo "==> Зупиняю $APP_NAME..."
  pkill -x "$APP_NAME" || true
  sleep 0.4
fi

for dir in "/Applications" "$HOME/Applications"; do
  if [[ -d "$dir/$APP_NAME.app" ]]; then
    echo "==> Видаляю $dir/$APP_NAME.app..."
    rm -rf "$dir/$APP_NAME.app"
  fi
done

if [[ "$PURGE" == true ]]; then
  echo "==> Видаляю збережені налаштування ($BUNDLE_ID)..."
  defaults delete "$BUNDLE_ID" 2>/dev/null || true
fi

echo "==> $APP_NAME видалено."
