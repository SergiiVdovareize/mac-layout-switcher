import Foundation
import LayoutSwitcherCore
import ServiceManagement

@MainActor
final class SettingsStore: ObservableObject {
    private static let storageKey = "LayoutSwitcher.Settings.v1"

    @Published var settings: SwitcherSettings {
        didSet {
            save()
            if oldValue.launchAtLogin != settings.launchAtLogin {
                applyLaunchAtLogin(settings.launchAtLogin)
            }
            onChange?(settings)
        }
    }

    var onChange: ((SwitcherSettings) -> Void)?

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode(SwitcherSettings.self, from: data) {
            var cleaned = decoded
            cleaned.perLayoutShortcuts = cleaned.perLayoutShortcuts.filter { key, _ in
                !LanguageFilter.isExcluded(id: key, localizedName: key, languages: [])
            }
            self.settings = cleaned
        } else {
            self.settings = .default
        }
        syncLaunchAtLoginStatus()
    }

    private func save() {
        if let encoded = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(encoded, forKey: Self.storageKey)
        }
    }

    private func syncLaunchAtLoginStatus() {
        guard Bundle.main.bundlePath.hasSuffix(".app") else { return }
        let isRegistered = SMAppService.mainApp.status == .enabled
        if settings.launchAtLogin != isRegistered {
            settings.launchAtLogin = isRegistered
        }
    }

    private func applyLaunchAtLogin(_ enable: Bool) {
        guard Bundle.main.bundlePath.hasSuffix(".app") else { return }
        do {
            if enable {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("LayoutSwitcher: failed to update launch-at-login: \(error.localizedDescription)")
        }
    }
}
