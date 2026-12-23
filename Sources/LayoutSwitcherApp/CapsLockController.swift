import Foundation
import IOKit
import IOKit.hidsystem

/// Controls hardware Caps Lock LED/modifier lock state via IOKit so short Caps Lock taps
/// can switch layouts instantaneously without leaving Caps Lock active.
enum CapsLockController {
    static func setCapsLockState(_ enabled: Bool) {
        withHIDConnection { connect in
            IOHIDSetModifierLockState(connect, Int32(kIOHIDCapsLockState), enabled)
        }
    }

    static func toggleCapsLockState() {
        withHIDConnection { connect in
            var state = false
            let kr = IOHIDGetModifierLockState(connect, Int32(kIOHIDCapsLockState), &state)
            if kr == KERN_SUCCESS {
                IOHIDSetModifierLockState(connect, Int32(kIOHIDCapsLockState), !state)
            }
        }
    }

    private static func withHIDConnection(_ body: (io_connect_t) -> Void) {
        let matching = IOServiceMatching(kIOHIDSystemClass)
        let service = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        guard service != 0 else { return }
        defer { IOObjectRelease(service) }

        var connect: io_connect_t = 0
        let openResult = IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connect)
        guard openResult == KERN_SUCCESS, connect != 0 else { return }
        defer { IOServiceClose(connect) }

        body(connect)
    }
}
