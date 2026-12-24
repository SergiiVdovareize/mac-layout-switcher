# mac-layout-switcher

Мінімалістична нативна утиліта для **macOS (13+)** на чистому Swift, яка забезпечує **миттєве перемикання розкладок клавіатури** без системних затримок, «відкатів» при швидкому друці та нав’язливих попапів.

> **Примітка:** підтримка російської мови повністю відсутня — як в інтерфейсі, так і на рівні самого перемикача (російські розкладки автоматично ігноруються).

---

## Можливості

- **Миттєве перемикання (~1–5 мс):** пряме перемикання через Carbon `TISSelectInputSource` із кешуванням розкладок у пам’яті та захистом від race condition при дуже швидкому друці.
- **Розумна клавіша `🌐` (Globe / Fn):**
  - коротке натискання (tap) миттєво перемикає мову;
  - rollover-захист при швидкому друці (відпускання попередньої літери під час натискання `Fn` не скасовує перемикання);
  - `Fn+Backspace` (Delete), `Fn+стрілки`, `Fn+F1..F12` продовжують працювати без змін.
- **Перехоплення власних і системних комбінацій через `CGEventTap`:**
  - стандартні комбінації (`⌃Space`, `⌘Space`, `⌥Space` тощо) спрацьовують **одразу на `keyDown`** і повністю поглинаються;
  - комбінації самих модифікаторів (`⌥⇧`, `⌘⇧`, `⌃⇧`);
  - одиночні короткі натискання окремих модифікаторів (наприклад, **Лівий `⌘` → EN**, **Правий `⌘` → UA**);
  - опційний швидкий **Caps Lock** (короткий тап — зміна мови, довге утримання — звичайний Caps Lock).
- **Мінімалістичний інтерфейс у menu bar:** без іконки в Dock (`LSUIElement = YES`), лише компактний код мови (`EN`, `UA` тощо) або іконка у треї.
- **Опційні зручності:**
  - пам’ять розкладки для кожного додатку;
  - вбудована діагностика налаштувань macOS (Accessibility, Secure Input, `🌐 → Do Nothing`, вимкнення системного індикатора біля курсора);
  - автоматичний watchdog відновлення `CGEventTap`, якщо macOS його призупинить;
  - автозапуск при вході в систему (`SMAppService`).

---

## Встановлення через командний рядок (macOS)

### Варіант 1: Без клонування репозиторію (готовий universal binary із GitHub Releases)

Не потребує `git clone`, Xcode чи локальної компіляції (потрібен лише авторизований [GitHub CLI `gh`](https://cli.github.com/), оскільки репозиторій приватний):

```bash
gh api -H "Accept: application/vnd.github.raw" repos/SergiiVdovareize/mac-layout-switcher/contents/scripts/install-release.sh | bash -s -- --configure-macos
```

Щоб кожного разу не копіювати цей рядок, додай один раз коротку команду `install-layout-switcher` у свій `~/.zshrc`:

```bash
echo 'alias install-layout-switcher="gh api -H \"Accept: application/vnd.github.raw\" repos/SergiiVdovareize/mac-layout-switcher/contents/scripts/install-release.sh | bash -s -- --configure-macos"' >> ~/.zshrc && source ~/.zshrc
```

Після цього встановлення або оновлення до найновішого релізу виконується однією простою командою:

```bash
install-layout-switcher
```

Або ж можна просто завантажити `LayoutSwitcher.zip` зі сторінки **Releases** у браузері, розпакувати й перенести `LayoutSwitcher.app` у `/Applications`.

---

### Варіант 2: Локальна збірка з вихідників (через `git clone`)

Потрібні лише **Xcode Command Line Tools** (якщо ще не встановлені — інсталятор сам запропонує `xcode-select --install`).

```bash
git clone https://github.com/SergiiVdovareize/mac-layout-switcher.git
cd mac-layout-switcher
./install.sh --configure-macos
```

Що зробить `--configure-macos` (опційно):
- виставить `Press 🌐 key to -> Do Nothing` (`AppleFnUsageType = 0`), щоб macOS не показувала власне повільне меню на кнопку `🌐`;
- вимкне плаваючу синю підказку розкладки біля курсора (`TSMLanguageIndicatorEnabled = false`).

Якщо хочеш встановити **без** змін системних `defaults`:

```bash
./install.sh
```

### Команди `make` (всередині репозиторію)

```bash
make test            # запустити unit-тести
make build           # зібрати build/LayoutSwitcher.app
make install         # зібрати і встановити в /Applications
make install-full    # встановити + застосувати рекомендовані параметри macOS
make install-release # встановити готовий реліз з GitHub Releases
make uninstall       # видалити додаток
```

---

## Перше налаштування після запуску (1 раз)

1. **Дозвіл Accessibility:**  
   *System Settings → Privacy & Security → Accessibility* → увімкніть **LayoutSwitcher**.  
   *(Слухач клавіш підхопиться автоматично протягом ~2 секунд без перезапуску).*
2. **Клавіша `🌐` (якщо не запускали з `--configure-macos`):**  
   *System Settings → Keyboard → Press 🌐 key to → Do Nothing* (або натисніть кнопку **«Вимкнути»** у секції *«Налаштування macOS і діагностика»* в меню додатку).
3. **Вимкніть дублюючі системні шорткати (рекомендовано):**  
   *System Settings → Keyboard → Keyboard Shortcuts → Input Sources* — зніміть галочку з комбінації, яку ви призначили в LayoutSwitcher.

---

## Видалення

```bash
./uninstall.sh         # видалити додаток
./uninstall.sh --purge # видалити додаток і збережені налаштування
```

---

## Відомі обмеження macOS

- **Поля введення паролів (Secure Input):** macOS із міркувань безпеки не передає натискання клавіш жодній сторонній програмі, доки фокус у полі пароля. У цей момент можна перемкнути мову кліком по іконці у menu bar.
- **Зовнішні не-Apple клавіатури:** на багатьох сторонніх клавіатурах клавіша `Fn` обробляється апаратно всередині самої клавіатури і не надсилає подію в macOS — для них використовуйте комбінації клавіш (`⌃Space`, `⌥⇧`, `Лівий/Правий ⌘` тощо).
