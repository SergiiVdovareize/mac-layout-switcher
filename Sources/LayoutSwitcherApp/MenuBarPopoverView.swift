import LayoutSwitcherCore
import SwiftUI

struct MenuBarPopoverView: View {
    @ObservedObject var settingsStore: SettingsStore
    @ObservedObject var statsStore: StatsStore
    @ObservedObject var inputSourceManager: InputSourceManager
    @ObservedObject var eventTapController: EventTapController
    @ObservedObject var diagnostics: SystemDiagnostics

    let onQuit: () -> Void
    let onRestartTap: () -> Void
    let onPreviewIndicator: () -> Void

    @State private var activeRecorderTarget: RecorderTarget?
    @State private var showExpertSettings = false
    @State private var showStatsDetails = false
    @State private var statsPeriod: StatsPeriod = .today

    enum StatsPeriod {
        case today
        case allTime
    }

    enum RecorderTarget: Equatable {
        case primaryCycle
        case secondaryCycle
        case layout(String)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            headerSection

            if !diagnostics.isAccessibilityGranted {
                accessibilityBanner
            }

            if diagnostics.isSecureInputEnabled {
                secureInputBanner
            }

            Divider()

            layoutsSection

            Divider()

            triggersSection

            Divider()

            optionsSection

            Divider()

            expertAndDiagnosticsSection

            Divider()

            statsSection

            Divider()

            footerSection
        }
        .padding(14)
        .frame(width: 336)
        .transaction { transaction in
            transaction.animation = nil
        }
        .onAppear {
            diagnostics.refresh()
            inputSourceManager.reloadAvailableLayouts()
            inputSourceManager.refreshCurrentLayout()
            statsStore.refreshForDisplay()
        }
        .onDisappear {
            if activeRecorderTarget != nil {
                activeRecorderTarget = nil
                eventTapController.cancelRecording()
            }
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(settingsStore.settings.isEnabled ? Color.accentColor.opacity(0.16) : Color.secondary.opacity(0.15))
                    .frame(width: 36, height: 30)
                Text(inputSourceManager.currentLayout?.shortCode ?? "—")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(settingsStore.settings.isEnabled ? .accentColor : .secondary)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text("Layout Switcher")
                        .font(.system(size: 13, weight: .semibold))
                    Text("v\(appVersion)")
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(
                            Capsule()
                                .fill(Color.secondary.opacity(0.14))
                        )
                }
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 7, height: 7)
                    Text(statusText)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            Toggle("", isOn: $settingsStore.settings.isEnabled)
                .toggleStyle(.switch)
                .labelsHidden()
        }
    }

    private var appVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.1.16"
    }

    private var statusColor: Color {
        if !settingsStore.settings.isEnabled { return .gray }
        if !diagnostics.isAccessibilityGranted || !eventTapController.isTapActive { return .orange }
        if diagnostics.isSecureInputEnabled { return .yellow }
        return .green
    }

    private var statusText: String {
        if !settingsStore.settings.isEnabled { return "На паузі" }
        if !diagnostics.isAccessibilityGranted { return "Потрібен дозвіл Accessibility" }
        if !eventTapController.isTapActive { return "Перехоплення неактивне" }
        if diagnostics.isSecureInputEnabled { return "Secure Input (поле пароля)" }
        return "Активний"
    }

    // MARK: - Banners

    private var accessibilityBanner: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Надайте дозвіл Accessibility, щоб програма могла миттєво перехоплювати клавіші.")
                .font(.system(size: 11))
                .foregroundColor(.primary)
            HStack(spacing: 8) {
                Button("Запросити дозвіл") {
                    diagnostics.promptAccessibilityPermission()
                }
                .controlSize(.small)

                Button("Відкрити налаштування") {
                    diagnostics.openAccessibilitySettings()
                }
                .controlSize(.small)
            }
        }
        .padding(9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.orange.opacity(0.14))
        )
    }

    private var secureInputBanner: some View {
        HStack(spacing: 6) {
            Image(systemName: "lock.shield")
                .foregroundColor(.orange)
            Text("macOS увімкнула Secure Input (поле пароля) — клавіатурні події тимчасово недоступні стороннім програмам.")
                .font(.system(size: 10.5))
                .foregroundColor(.secondary)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(Color.yellow.opacity(0.12))
        )
    }

    // MARK: - Active Layouts

    private var layoutsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Активні розкладки")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)

            if inputSourceManager.availableLayouts.isEmpty {
                Text("Не знайдено підтримуваних розкладок у macOS.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            } else {
                ForEach(inputSourceManager.availableLayouts) { layout in
                    Button(action: {
                        _ = inputSourceManager.selectLayout(id: layout.id)
                    }) {
                        HStack(spacing: 6) {
                            Text(layout.shortCode)
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .frame(width: 26, height: 18)
                                .background(
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(isCurrent(layout) ? Color.accentColor : Color.secondary.opacity(0.18))
                                )
                                .foregroundColor(isCurrent(layout) ? .white : .primary)

                            Text(layout.localizedName)
                                .font(.system(size: 12))
                                .lineLimit(1)

                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func isCurrent(_ layout: KeyboardLayout) -> Bool {
        inputSourceManager.currentLayout?.id == layout.id
    }

    // MARK: - Triggers

    private var triggersSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Перемикання мови")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)

            Toggle(isOn: $settingsStore.settings.globeKeyEnabled) {
                HStack(spacing: 5) {
                    Text("🌐 Клавіша Globe (Fn)")
                        .font(.system(size: 12))
                    Text("короткий тап")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
            }
            .toggleStyle(.checkbox)

            HStack {
                Text("Комбінація клавіш")
                    .font(.system(size: 12))
                Spacer()
                ShortcutRecorderButton(
                    shortcut: settingsStore.settings.cycleShortcut,
                    placeholder: "Не задано",
                    isRecordingThis: activeRecorderTarget == .primaryCycle,
                    onStartRecording: { startRecording(.primaryCycle) },
                    onCancelRecording: { stopRecording() },
                    onClear: { settingsStore.settings.cycleShortcut = nil }
                )
            }

            HStack(spacing: 5) {
                Text("Пресети:")
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                presetChip("⌃Space", shortcut: .controlSpace)
                presetChip("⌘Space", shortcut: .commandSpace)
                presetChip("⌥⇧", shortcut: .optionShift)
                presetChip("⌘⇧", shortcut: .commandShift)
            }

            Toggle(isOn: $settingsStore.settings.capsLockSwitchEnabled) {
                HStack(spacing: 5) {
                    Text("⇪ Caps Lock")
                        .font(.system(size: 12))
                    Text("тап — мова, утримання — Caps")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
            }
            .toggleStyle(.checkbox)
        }
    }

    private func presetChip(_ title: String, shortcut: KeyShortcut) -> some View {
        let isSelected = settingsStore.settings.cycleShortcut == shortcut
        return Button(title) {
            settingsStore.settings.cycleShortcut = shortcut
        }
        .font(.system(size: 10.5, weight: .medium, design: .rounded))
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(
            RoundedRectangle(cornerRadius: 4)
                .fill(isSelected ? Color.accentColor.opacity(0.22) : Color.secondary.opacity(0.12))
        )
        .foregroundColor(isSelected ? .accentColor : .primary)
        .buttonStyle(.plain)
    }

    // MARK: - Basic Options

    private var optionsSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("Пам’ятати розкладку для кожного додатку", isOn: $settingsStore.settings.perAppMemoryEnabled)
                .font(.system(size: 12))
                .toggleStyle(.checkbox)

            Toggle("Показувати код мови у menu bar", isOn: $settingsStore.settings.showCodeInMenuBar)
                .font(.system(size: 12))
                .toggleStyle(.checkbox)

            Toggle("Показувати підказку мови біля курсора", isOn: $settingsStore.settings.showCursorIndicator)
                .font(.system(size: 12))
                .toggleStyle(.checkbox)
        }
    }

    // MARK: - Expert Settings & Diagnostics

    private var expertAndDiagnosticsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: {
                showExpertSettings.toggle()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: showExpertSettings ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 10)
                    Text("Експертні налаштування і діагностика")
                        .font(.system(size: 11.5, weight: .medium))
                    if diagnosticsNeedsAttention {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 6, height: 6)
                    }
                    Spacer()
                }
                .padding(.vertical, 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showExpertSettings {
                VStack(alignment: .leading, spacing: 9) {
                // Secondary shortcut
                HStack {
                    Text("Додаткова комбінація")
                        .font(.system(size: 11.5))
                    Spacer()
                    ShortcutRecorderButton(
                        shortcut: settingsStore.settings.secondaryCycleShortcut,
                        placeholder: "Не задано",
                        isRecordingThis: activeRecorderTarget == .secondaryCycle,
                        onStartRecording: { startRecording(.secondaryCycle) },
                        onCancelRecording: { stopRecording() },
                        onClear: { settingsStore.settings.secondaryCycleShortcut = nil }
                    )
                }

                // Per-layout direct hotkeys
                if !inputSourceManager.availableLayouts.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Окремі хоткії для кожної мови")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)

                        ForEach(inputSourceManager.availableLayouts) { layout in
                            HStack {
                                Text("\(layout.shortCode) — \(layout.localizedName)")
                                    .font(.system(size: 11))
                                    .lineLimit(1)
                                Spacer()
                                ShortcutRecorderButton(
                                    shortcut: settingsStore.settings.perLayoutShortcuts[layout.id],
                                    placeholder: "Задати",
                                    isRecordingThis: activeRecorderTarget == .layout(layout.id),
                                    onStartRecording: { startRecording(.layout(layout.id)) },
                                    onCancelRecording: { stopRecording() },
                                    onClear: { settingsStore.settings.perLayoutShortcuts.removeValue(forKey: layout.id) }
                                )
                            }
                        }
                    }
                }

                Divider()

                // Cursor indicator appearance & position
                VStack(alignment: .leading, spacing: 6) {
                    Text("Підказка біля курсора")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.secondary)

                    HStack {
                        Text("Розташування")
                            .font(.system(size: 11))
                        Spacer()
                        Picker("", selection: $settingsStore.settings.cursorIndicatorPosition) {
                            ForEach(CursorIndicatorPosition.allCases, id: \.self) { pos in
                                Text(pos.displayName).tag(pos)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 130)
                        .controlSize(.small)
                    }

                    HStack {
                        Text("Стиль")
                            .font(.system(size: 11))
                        Spacer()
                        Picker("", selection: $settingsStore.settings.cursorIndicatorStyle) {
                            ForEach(CursorIndicatorStyle.allCases, id: \.self) { style in
                                Text(style.displayName).tag(style)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 130)
                        .controlSize(.small)
                    }

                    HStack {
                        Text("Розмір")
                            .font(.system(size: 11))
                        Spacer()
                        Picker("", selection: $settingsStore.settings.cursorIndicatorSize) {
                            ForEach(CursorIndicatorSize.allCases, id: \.self) { size in
                                Text(size.displayName).tag(size)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .frame(width: 170)
                        .controlSize(.small)
                    }

                    HStack {
                        Text("Тривалість: \(String(format: "%.2f с", settingsStore.settings.cursorIndicatorDurationSeconds))")
                            .font(.system(size: 11))
                        Spacer()
                        Stepper(
                            "",
                            value: $settingsStore.settings.cursorIndicatorDurationMs,
                            in: 250...2000,
                            step: 100
                        )
                        .labelsHidden()
                        .controlSize(.small)
                    }
                }
                .disabled(!settingsStore.settings.showCursorIndicator)
                .opacity(settingsStore.settings.showCursorIndicator ? 1.0 : 0.5)
                .onChange(of: settingsStore.settings.cursorIndicatorPosition) { _ in onPreviewIndicator() }
                .onChange(of: settingsStore.settings.cursorIndicatorStyle) { _ in onPreviewIndicator() }
                .onChange(of: settingsStore.settings.cursorIndicatorSize) { _ in onPreviewIndicator() }

                Divider()

                // System & Startup options
                Toggle("Запускати автоматично з macOS", isOn: $settingsStore.settings.launchAtLogin)
                    .font(.system(size: 11.5))
                    .toggleStyle(.checkbox)

                Toggle(isOn: $settingsStore.settings.useHIDEventTap) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Глибоке HID-перехоплення")
                            .font(.system(size: 11.5))
                        Text("Для агресивного перехоплення системних шорткатів (може запросити Input Monitoring)")
                            .font(.system(size: 9.5))
                            .foregroundColor(.secondary)
                    }
                }
                .toggleStyle(.checkbox)

                Divider()

                // macOS Diagnostics
                HStack {
                    Image(systemName: diagnostics.globeKeyAction == .doNothing ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundColor(diagnostics.globeKeyAction == .doNothing ? .green : .orange)
                    Text("Системна дія 🌐: \(diagnostics.globeKeyAction.localizedDescription)")
                        .font(.system(size: 10.5))
                    Spacer()
                    if diagnostics.globeKeyAction != .doNothing {
                        Button("Вимкнути") {
                            diagnostics.setGlobeKeyToDoNothing()
                        }
                        .controlSize(.mini)
                    }
                }

                HStack {
                    Image(systemName: !diagnostics.isFloatingIndicatorEnabled ? "checkmark.circle.fill" : "info.circle.fill")
                        .foregroundColor(!diagnostics.isFloatingIndicatorEnabled ? .green : .blue)
                    Text(diagnostics.isFloatingIndicatorEnabled ? "Системний індикатор біля курсора увімкнений" : "Системний індикатор біля курсора вимкнений")
                        .font(.system(size: 10.5))
                    Spacer()
                    Button(diagnostics.isFloatingIndicatorEnabled ? "Вимкнути" : "Увімкнути") {
                        diagnostics.setFloatingIndicator(enabled: !diagnostics.isFloatingIndicatorEnabled)
                    }
                    .controlSize(.mini)
                }

                if diagnostics.hasEnabledSystemInputHotkeys {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(.orange)
                        Text("Системні шорткати Input Sources увімкнені")
                            .font(.system(size: 10.5))
                        Spacer()
                        Button("Клавіатура") {
                            diagnostics.openKeyboardSettings()
                        }
                        .controlSize(.mini)
                    }
                }

                HStack(spacing: 6) {
                    Button("Accessibility") {
                        diagnostics.openAccessibilitySettings()
                    }
                    .controlSize(.mini)
                    Button("Input Monitoring") {
                        diagnostics.openInputMonitoringSettings()
                    }
                    .controlSize(.mini)
                    Button("Клавіатура") {
                        diagnostics.openKeyboardSettings()
                    }
                    .controlSize(.mini)
                }

                Button(action: onRestartTap) {
                    Label("Перезапустити слухач клавіш", systemImage: "arrow.clockwise")
                        .font(.system(size: 11))
                }
                .controlSize(.small)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.secondary.opacity(0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.secondary.opacity(0.16), lineWidth: 1)
                )
                .padding(.top, 6)
            }
        }
    }

    private var diagnosticsNeedsAttention: Bool {
        !diagnostics.isAccessibilityGranted
            || (settingsStore.settings.globeKeyEnabled && diagnostics.globeKeyAction != .doNothing)
            || diagnostics.hasEnabledSystemInputHotkeys
    }

    // MARK: - Stats Section

    private var statsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: {
                statsStore.refreshForDisplay()
                showStatsDetails.toggle()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: showStatsDetails ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 10)
                    Text("Статистика набору")
                        .font(.system(size: 11.5, weight: .medium))
                    Spacer()
                }
                .padding(.vertical, 2)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showStatsDetails {
                statsDetailsSection
                    .padding(.top, 6)
            }
        }
    }

    private var statsDetailsSection: some View {
        let items = displayedStatsItems
        let totalChars = items.reduce(0) { $0 + $1.characters }

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Picker("", selection: $statsPeriod) {
                    Text("Сьогодні").tag(StatsPeriod.today)
                    Text("Увесь час").tag(StatsPeriod.allTime)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 156)
                .controlSize(.mini)

                Spacer()

                Button("Скинути") {
                    statsStore.reset()
                }
                .controlSize(.mini)
                .disabled(statsStore.snapshot.allTime.isEmpty)
            }

            if items.isEmpty {
                Text("Поки що немає даних.")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(items, id: \.shortCode) { item in
                        let pct = totalChars > 0 ? Int((Double(item.characters) / Double(totalChars) * 100).rounded()) : 0
                        HStack(spacing: 5) {
                            Circle()
                                .fill(statsColor(for: item.shortCode))
                                .frame(width: 7, height: 7)
                            Text(item.shortCode)
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .frame(width: 22, alignment: .leading)
                            Text(TypingStatsFormatter.formatCharacters(item.characters))
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                            Text("·")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.secondary)
                            Text(TypingStatsFormatter.formatDuration(item.activeSeconds))
                                .font(.system(size: 10.5, design: .rounded))
                                .foregroundColor(.secondary)
                            Spacer(minLength: 4)
                            Text("\(pct)%")
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .foregroundColor(statsColor(for: item.shortCode))
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    }
                }

                if totalChars > 0 {
                    distributionBar(items: items, totalChars: totalChars)
                        .frame(height: 6)
                        .padding(.top, 2)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.secondary.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(Color.secondary.opacity(0.16), lineWidth: 1)
        )
    }

    private var displayedStatsItems: [LanguageUsageStats] {
        switch statsPeriod {
        case .today:
            return statsStore.snapshot.sortedDaily()
        case .allTime:
            return statsStore.snapshot.sortedAllTime()
        }
    }

    private func distributionBar(items: [LanguageUsageStats], totalChars: Int) -> some View {
        GeometryReader { geo in
            let positiveItems = items.filter { $0.characters > 0 }
            let spacing: CGFloat = positiveItems.count > 1 ? 1.5 : 0
            let availableWidth = max(0, geo.size.width - spacing * CGFloat(max(0, positiveItems.count - 1)))

            HStack(spacing: spacing) {
                ForEach(positiveItems, id: \.shortCode) { item in
                    let fraction = CGFloat(item.characters) / CGFloat(totalChars)
                    Rectangle()
                        .fill(statsColor(for: item.shortCode))
                        .frame(width: max(3, availableWidth * fraction))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .clipShape(Capsule())
        }
    }

    private func statsColor(for shortCode: String) -> Color {
        switch shortCode.uppercased() {
        case "UA": return .blue
        case "EN", "US", "GB": return .orange
        case "PL": return .red
        case "DE": return .green
        case "FR": return .purple
        case "ES": return .pink
        default:
            let palette: [Color] = [.teal, .indigo, .mint, .cyan]
            let idx = abs(shortCode.hashValue) % palette.count
            return palette[idx]
        }
    }

    // MARK: - Footer

    private var footerSection: some View {
        HStack {
            Spacer()
            Button(action: onQuit) {
                Text("Вийти")
                    .font(.system(size: 11.5, weight: .medium))
            }
            .buttonStyle(.plain)
            .foregroundColor(.red)
        }
    }

    // MARK: - Recording Helpers

    private func startRecording(_ target: RecorderTarget) {
        activeRecorderTarget = target
        eventTapController.beginRecordingShortcut { captured in
            DispatchQueue.main.async {
                if let captured {
                    switch target {
                    case .primaryCycle:
                        settingsStore.settings.cycleShortcut = captured
                    case .secondaryCycle:
                        settingsStore.settings.secondaryCycleShortcut = captured
                    case let .layout(layoutID):
                        settingsStore.settings.perLayoutShortcuts[layoutID] = captured
                    }
                }
                if activeRecorderTarget == target {
                    activeRecorderTarget = nil
                }
            }
        }
    }

    private func stopRecording() {
        activeRecorderTarget = nil
        eventTapController.cancelRecording()
    }
}
