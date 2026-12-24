# Правила проєкту `mac-layout-switcher`

Цей файл визначає базові стандарти якості для всіх змін у репозиторії.

## 1. Архітектура
- **`LayoutSwitcherCore`** — чиста, платформонезалежна бізнес-логіка (state machine, моделі розкладок, фільтрація, налаштування). Заборонено імпортувати `AppKit`, `SwiftUI`, `Carbon`, `ApplicationServices` у `LayoutSwitcherCore`.
- **`LayoutSwitcherApp`** — системний шар macOS (`CGEventTap`, `Carbon TIS`, `AXUIElement`, `IOKit`, `SwiftUI`). Уся нетривіальна логіка має виноситися в `LayoutSwitcherCore` і покриватися тестами.
- Зберігай проєкт простим і мінімалістичним — без зайвих абстракцій і зовнішніх залежностей.

## 2. Версіонування (обов’язково при змінах коду)
- При **будь-якій** зміні коду застосунку (`Sources/` або `Resources/`):
  - підіймай `CFBundleShortVersionString` (наприклад `0.1.10` → `0.1.11`) та `CFBundleVersion` (+1) у `Resources/Info.plist`;
  - синхронізуй fallback-версію у `Sources/LayoutSwitcherApp/MenuBarPopoverView.swift`.

## 3. Продуктивність і надійність на macOS
- **Нульова затримка на шляху натискання клавіш:** `CGEventTap` та обробка перемикання не повинні робити важкий I/O, синхронні `Process.waitUntilExit()` або зайві алокації на main thread.
- **Очищення ресурсів:** усі `Timer`, `DispatchWorkItem`, `NotificationCenter` observers і `CGEventTap` повинні коректно зупинятися/очищатися.
- **Мова:** російська мова заборонена в UI, коментарях, тестах і комітах (лише українська або англійська для технічних термінів/коду).

## 4. Мінімальний чек перед завершенням задачі
1. Запустити `swift test` — усі тести мають проходити без винятків.
2. Перевірити `git diff` (або викликати роль `code-reviewer`).
3. Якщо змінювався код застосунку — зібрати та перевірити білд (`./scripts/build-app.sh` або `./install.sh --configure-macos`).
