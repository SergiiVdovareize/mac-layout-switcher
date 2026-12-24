import AppKit
import LayoutSwitcherCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!

    private let settingsStore = SettingsStore()
    private let statsStore = StatsStore()
    private let inputSourceManager = InputSourceManager()
    private let eventTapController = EventTapController()
    private let diagnostics = SystemDiagnostics()
    private let cursorIndicator = CursorIndicatorController()
    private lazy var perAppTracker = PerAppLayoutTracker(inputSourceManager: inputSourceManager)
    private var hasFinishedSetup = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupWiring()
        setupStatusItem()
        setupPopover()

        if !diagnostics.isAccessibilityGranted {
            diagnostics.promptAccessibilityPermission()
        }

        eventTapController.start()
        updateStatusItemAppearance()
        hasFinishedSetup = true
    }

    func applicationWillTerminate(_ notification: Notification) {
        eventTapController.stop()
        statsStore.pauseSessionAndSave()
    }

    // MARK: - Wiring

    private func setupWiring() {
        let initial = settingsStore.settings
        eventTapController.updateSettings(initial)
        inputSourceManager.updatePreferredOrder(initial.preferredOrder)
        perAppTracker.setEnabled(initial.perAppMemoryEnabled)

        settingsStore.onChange = { [weak self] newSettings in
            guard let self else { return }
            self.eventTapController.updateSettings(newSettings)
            self.inputSourceManager.updatePreferredOrder(newSettings.preferredOrder)
            self.perAppTracker.setEnabled(newSettings.perAppMemoryEnabled)
            if !newSettings.isEnabled {
                self.statsStore.pauseSessionAndSave()
            }
            if !newSettings.showCursorIndicator {
                self.cursorIndicator.hideImmediately()
            }
            self.updateStatusItemAppearance()
        }

        inputSourceManager.onLayoutChanged = { [weak self] layout in
            guard let self else { return }
            self.statsStore.recordLayoutChanged(to: layout.shortCode)
            self.perAppTracker.recordLayoutForFrontmostApp(layout)
            self.updateStatusItemAppearance()
            if self.hasFinishedSetup && self.settingsStore.settings.showCursorIndicator {
                self.cursorIndicator.show(code: layout.shortCode, settings: self.settingsStore.settings)
            }
        }

        eventTapController.onAction = { [weak self] action in
            guard let self else { return }
            switch action {
            case .none:
                break
            case .switchNext:
                _ = self.inputSourceManager.switchToNextLayout()
            case .switchNextResettingCapsLock:
                CapsLockController.setCapsLockState(false)
                _ = self.inputSourceManager.switchToNextLayout()
            case let .selectLayout(id):
                _ = self.inputSourceManager.selectLayout(id: id)
            case .toggleCapsLockHardware:
                CapsLockController.toggleCapsLockState()
            }
        }

        eventTapController.onKeyDownForStats = { [weak self] keyCode, modifiers, isAutoRepeat in
            guard let self, self.settingsStore.settings.isEnabled else { return }
            let code = self.inputSourceManager.currentLayout?.shortCode
            self.statsStore.recordKeyDown(
                keyCode: keyCode,
                modifiers: modifiers,
                isAutoRepeat: isAutoRepeat,
                layoutShortCode: code
            )
        }

        eventTapController.onStatusRefreshNeeded = { [weak self] in
            Task { @MainActor in
                self?.diagnostics.refresh()
                self?.updateStatusItemAppearance()
            }
        }
    }

    // MARK: - Status Item & Popover

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(handleStatusItemClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = false
        let hostingController = NSHostingController(
            rootView: MenuBarPopoverView(
                settingsStore: settingsStore,
                statsStore: statsStore,
                inputSourceManager: inputSourceManager,
                eventTapController: eventTapController,
                diagnostics: diagnostics,
                onQuit: { NSApp.terminate(nil) },
                onRestartTap: { [weak self] in
                    self?.eventTapController.restart()
                    self?.diagnostics.refresh()
                    self?.updateStatusItemAppearance()
                },
                onPreviewIndicator: { [weak self] in
                    guard let self, self.settingsStore.settings.showCursorIndicator else { return }
                    let code = self.inputSourceManager.currentLayout?.shortCode ?? "EN"
                    self.cursorIndicator.show(code: code, settings: self.settingsStore.settings, allowMouseFallback: true)
                }
            )
        )
        hostingController.sizingOptions = [.preferredContentSize]
        popover.contentViewController = hostingController
    }

    private func updateStatusItemAppearance() {
        guard let button = statusItem?.button else { return }

        let enabled = settingsStore.settings.isEnabled
        let showCode = settingsStore.settings.showCodeInMenuBar
        let code = inputSourceManager.currentLayout?.shortCode ?? "🌐"

        if showCode {
            button.image = nil
            let font = NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold)
            let color: NSColor = enabled ? .labelColor : .tertiaryLabelColor
            button.attributedTitle = NSAttributedString(
                string: code,
                attributes: [
                    .font: font,
                    .foregroundColor: color
                ]
            )
        } else {
            button.attributedTitle = NSAttributedString(string: "")
            let symbolName = enabled ? "globe" : "globe.badge.chevron.backward"
            let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Layout Switcher")
            img?.isTemplate = true
            button.image = img
        }
    }

    @objc private func handleStatusItemClick(_ sender: AnyObject?) {
        guard let event = NSApp.currentEvent else {
            togglePopover()
            return
        }

        if event.type == .rightMouseUp {
            showContextMenu()
        } else {
            togglePopover()
        }
    }

    private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            diagnostics.refresh()
            inputSourceManager.reloadAvailableLayouts()
            inputSourceManager.refreshCurrentLayout()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func showContextMenu() {
        if popover.isShown {
            popover.performClose(nil)
        }

        let menu = NSMenu()
        for layout in inputSourceManager.availableLayouts {
            let item = NSMenuItem(
                title: "\(layout.shortCode) — \(layout.localizedName)",
                action: #selector(selectLayoutFromMenu(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = layout.id
            item.state = (inputSourceManager.currentLayout?.id == layout.id) ? .on : .off
            menu.addItem(item)
        }

        menu.addItem(.separator())

        let toggleItem = NSMenuItem(
            title: settingsStore.settings.isEnabled ? "Призупинити перехоплення" : "Увімкнути перехоплення",
            action: #selector(toggleEnabledFromMenu),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        let restartItem = NSMenuItem(
            title: "Перезапустити слухач клавіш",
            action: #selector(restartTapFromMenu),
            keyEquivalent: ""
        )
        restartItem.target = self
        menu.addItem(restartItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Вийти",
            action: #selector(quitFromMenu),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func selectLayoutFromMenu(_ sender: NSMenuItem) {
        guard let layoutID = sender.representedObject as? String else { return }
        _ = inputSourceManager.selectLayout(id: layoutID)
    }

    @objc private func toggleEnabledFromMenu() {
        settingsStore.settings.isEnabled.toggle()
    }

    @objc private func restartTapFromMenu() {
        eventTapController.restart()
        diagnostics.refresh()
        updateStatusItemAppearance()
    }

    @objc private func quitFromMenu() {
        NSApp.terminate(nil)
    }
}
