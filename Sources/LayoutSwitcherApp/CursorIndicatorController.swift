import AppKit
import ApplicationServices
import LayoutSwitcherCore
import SwiftUI

/// Non-activating, zero-latency floating badge HUD that appears near the text caret
/// (with mouse fallback) and follows the text caret while visible.
@MainActor
final class CursorIndicatorController {
    private let panel: NSPanel
    private let model = IndicatorModel()
    private var hideWorkItem: DispatchWorkItem?
    private var trackingTimer: Timer?
    private var currentPosition: CursorIndicatorPosition = .above
    private var lastOrigin: NSPoint?
    private var hasLockedToCaret = false
    private var enabledAXPids: Set<pid_t> = []

    private final class IndicatorModel: ObservableObject {
        @Published var code: String = "EN"
        @Published var style: CursorIndicatorStyle = .accent
        @Published var size: CursorIndicatorSize = .medium
    }

    private struct IndicatorPillView: View {
        @ObservedObject var model: IndicatorModel

        var body: some View {
            Text(model.code)
                .font(.system(size: fontSize, weight: .bold, design: .rounded))
                .foregroundColor(textColor)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, verticalPadding)
                .background(backgroundView)
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(borderColor, lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(0.22), radius: 4, x: 0, y: 2)
                .padding(6)
        }

        private var fontSize: CGFloat {
            switch model.size {
            case .compact: return 10
            case .medium: return 12
            case .large: return 14
            }
        }

        private var horizontalPadding: CGFloat {
            switch model.size {
            case .compact: return 7
            case .medium: return 9
            case .large: return 11
            }
        }

        private var verticalPadding: CGFloat {
            switch model.size {
            case .compact: return 2.5
            case .medium: return 4
            case .large: return 5
            }
        }

        private var textColor: Color {
            switch model.style {
            case .accent, .dark:
                return .white
            case .glass, .light:
                return Color(NSColor.labelColor)
            }
        }

        private var borderColor: Color {
            switch model.style {
            case .accent, .dark:
                return Color.white.opacity(0.22)
            case .glass:
                return Color.primary.opacity(0.18)
            case .light:
                return Color.black.opacity(0.12)
            }
        }

        @ViewBuilder
        private var backgroundView: some View {
            switch model.style {
            case .accent:
                RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.accentColor)
            case .glass:
                RoundedRectangle(cornerRadius: 5, style: .continuous).fill(.ultraThinMaterial)
            case .dark:
                RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color(NSColor(white: 0.14, alpha: 0.94)))
            case .light:
                RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color(NSColor(white: 0.97, alpha: 0.96)))
            }
        }
    }

    init() {
        let contentView = NSHostingView(rootView: IndicatorPillView(model: model))
        contentView.frame = NSRect(x: 0, y: 0, width: 64, height: 38)

        let p = NSPanel(
            contentRect: contentView.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isFloatingPanel = true
        p.level = .popUpMenu
        p.animationBehavior = .none
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.contentView = contentView
        self.panel = p
    }

    func show(code: String, settings: SwitcherSettings, allowMouseFallback: Bool = false) {
        hideWorkItem?.cancel()
        model.code = code
        model.style = settings.cursorIndicatorStyle
        model.size = settings.cursorIndicatorSize
        currentPosition = settings.cursorIndicatorPosition
        lastOrigin = nil
        hasLockedToCaret = false

        if let hosting = panel.contentView as? NSHostingView<IndicatorPillView> {
            hosting.layoutSubtreeIfNeeded()
            let fitting = hosting.fittingSize
            panel.setContentSize(NSSize(width: max(42, fitting.width), height: max(28, fitting.height)))
        }

        if let caretRect = focusedCaretCocoaRect() {
            hasLockedToCaret = true
            let origin = positionOrigin(around: caretRect, size: panel.frame.size, position: currentPosition)
            lastOrigin = origin
            panel.setFrameOrigin(origin)
            panel.alphaValue = 1.0
            panel.orderFrontRegardless()
            startCaretTracking()
        } else if allowMouseFallback {
            let origin = mouseFallbackOrigin(for: panel.frame.size, position: currentPosition)
            lastOrigin = origin
            panel.setFrameOrigin(origin)
            panel.alphaValue = 1.0
            panel.orderFrontRegardless()
            stopCaretTracking()
        } else {
            hideImmediately()
            return
        }

        let work = DispatchWorkItem { [weak self] in
            self?.hideImmediately()
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + settings.cursorIndicatorDurationSeconds, execute: work)
    }

    func hideImmediately() {
        hideWorkItem?.cancel()
        hideWorkItem = nil
        stopCaretTracking()
        panel.orderOut(nil)
    }

    // MARK: - Text Caret Positioning & Tracking

    private func startCaretTracking() {
        stopCaretTracking()
        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateOriginForCurrentCaret()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        trackingTimer = timer
    }

    private func stopCaretTracking() {
        trackingTimer?.invalidate()
        trackingTimer = nil
        lastOrigin = nil
        hasLockedToCaret = false
    }

    private func updateOriginForCurrentCaret() {
        guard let caretRect = focusedCaretCocoaRect() else {
            return
        }
        hasLockedToCaret = true
        let origin = positionOrigin(around: caretRect, size: panel.frame.size, position: currentPosition)

        if let last = lastOrigin, last == origin {
            return
        }
        lastOrigin = origin
        panel.setFrameOrigin(origin)
    }

    private func positionOrigin(around caretRect: NSRect, size: NSSize, position: CursorIndicatorPosition) -> NSPoint {
        let raw: NSPoint
        switch position {
        case .above:
            raw = NSPoint(x: caretRect.minX - 6, y: caretRect.maxY + 4)
        case .below:
            raw = NSPoint(x: caretRect.minX - 6, y: caretRect.minY - size.height - 4)
        case .right:
            raw = NSPoint(x: caretRect.maxX + 6, y: caretRect.midY - size.height / 2)
        case .left:
            raw = NSPoint(x: caretRect.minX - size.width - 6, y: caretRect.midY - size.height / 2)
        }
        return clampToScreen(raw, size: size)
    }

    private func mouseFallbackOrigin(for size: NSSize, position: CursorIndicatorPosition) -> NSPoint {
        let mouse = NSEvent.mouseLocation
        let fallback: NSPoint
        switch position {
        case .above:
            fallback = NSPoint(x: mouse.x + 12, y: mouse.y + 14)
        case .below:
            fallback = NSPoint(x: mouse.x + 12, y: mouse.y - size.height - 10)
        case .right:
            fallback = NSPoint(x: mouse.x + 16, y: mouse.y - size.height / 2)
        case .left:
            fallback = NSPoint(x: mouse.x - size.width - 12, y: mouse.y - size.height / 2)
        }
        return clampToScreen(fallback, size: size)
    }

    private func clampToScreen(_ point: NSPoint, size: NSSize) -> NSPoint {
        let targetScreen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main
        guard let visible = targetScreen?.visibleFrame else { return point }
        let clampedX = min(max(point.x, visible.minX + 4), visible.maxX - size.width - 4)
        let clampedY = min(max(point.y, visible.minY + 4), visible.maxY - size.height - 4)
        return NSPoint(x: clampedX, y: clampedY)
    }

    /// Queries the focused UI element's exact text caret bounds via Accessibility API.
    private func focusedCaretCocoaRect() -> NSRect? {
        if let element = resolveFocusedElement(),
           let rect = extractCaretRect(from: element) {
            return rect
        }

        // Electron / Chromium apps often omit AX text attributes until
        // AXManualAccessibility / AXEnhancedUserInterface is enabled on the app element.
        if let app = NSWorkspace.shared.frontmostApplication {
            let pid = app.processIdentifier
            if !enabledAXPids.contains(pid) {
                enabledAXPids.insert(pid)
                let appElement = AXUIElementCreateApplication(pid)
                AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
                AXUIElementSetAttributeValue(appElement, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)

                if let element = resolveFocusedElement(),
                   let rect = extractCaretRect(from: element) {
                    return rect
                }
            }
        }

        return nil
    }

    private func extractCaretRect(from element: AXUIElement) -> NSRect? {
        if let rect = caretRectFromSelectedTextRange(element) {
            return rect
        }
        if let rect = caretRectFromTextMarkerRange(element) {
            return rect
        }
        return nil
    }

    private func resolveFocusedElement() -> AXUIElement? {
        let systemWide = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(systemWide, 0.05)
        var focusedRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
           let focusedElement = focusedRef,
           CFGetTypeID(focusedElement) == AXUIElementGetTypeID() {
            let el = focusedElement as! AXUIElement
            AXUIElementSetMessagingTimeout(el, 0.05)
            return el
        }

        if let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier {
            let appElement = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(appElement, 0.05)
            var appFocusedRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &appFocusedRef) == .success,
               let focusedElement = appFocusedRef,
               CFGetTypeID(focusedElement) == AXUIElementGetTypeID() {
                let el = focusedElement as! AXUIElement
                AXUIElementSetMessagingTimeout(el, 0.05)
                return el
            }
        }

        return nil
    }

    private func caretRectFromSelectedTextRange(_ element: AXUIElement) -> NSRect? {
        var rangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
              let rangeValue = rangeRef else {
            return nil
        }

        if let rect = boundsForRange(element, rangeValue: rangeValue) {
            return rect
        }

        // Some editors return an empty rect for a 0-length caret at the end of text;
        // query the preceding character and anchor to its right edge.
        if CFGetTypeID(rangeValue) == AXValueGetTypeID() {
            var cfRange = CFRange(location: 0, length: 0)
            if AXValueGetValue(rangeValue as! AXValue, .cfRange, &cfRange),
               cfRange.length == 0,
               cfRange.location > 0 {
                var prevRange = CFRange(location: cfRange.location - 1, length: 1)
                if let prevRangeValue = AXValueCreate(.cfRange, &prevRange),
                   let prevQuartz = quartzBoundsForRange(element, rangeValue: prevRangeValue) {
                    let caretQuartz = CGRect(
                        x: prevQuartz.maxX,
                        y: prevQuartz.minY,
                        width: 1,
                        height: prevQuartz.height
                    )
                    return quartzToCocoa(caretQuartz)
                }
            }
        }

        return nil
    }

    private func boundsForRange(_ element: AXUIElement, rangeValue: CFTypeRef) -> NSRect? {
        guard let quartzRect = quartzBoundsForRange(element, rangeValue: rangeValue) else {
            return nil
        }
        return quartzToCocoa(quartzRect)
    }

    private func quartzBoundsForRange(_ element: AXUIElement, rangeValue: CFTypeRef) -> CGRect? {
        var boundsRef: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXBoundsForRangeParameterizedAttribute as CFString,
            rangeValue,
            &boundsRef
        ) == .success,
              let boundsValue = boundsRef else {
            return nil
        }
        return rectFromAXValue(boundsValue)
    }

    private func caretRectFromTextMarkerRange(_ element: AXUIElement) -> NSRect? {
        var markerRangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, "AXSelectedTextMarkerRange" as CFString, &markerRangeRef) == .success,
              let markerRange = markerRangeRef else {
            return nil
        }

        var boundsRef: CFTypeRef?
        guard AXUIElementCopyParameterizedAttributeValue(
            element,
            "AXBoundsForTextMarkerRange" as CFString,
            markerRange,
            &boundsRef
        ) == .success,
              let boundsValue = boundsRef,
              let quartzRect = rectFromAXValue(boundsValue) else {
            return nil
        }
        return quartzToCocoa(quartzRect)
    }

    private func rectFromAXValue(_ value: CFTypeRef) -> CGRect? {
        guard CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }
        var quartzRect = CGRect.zero
        guard AXValueGetValue(value as! AXValue, .cgRect, &quartzRect),
              quartzRect.height > 0,
              quartzRect.origin.x.isFinite,
              quartzRect.origin.y.isFinite else {
            return nil
        }
        return quartzRect
    }

    private func quartzToCocoa(_ quartzRect: CGRect) -> NSRect? {
        guard let primaryScreenHeight = NSScreen.screens.first?.frame.height else {
            return nil
        }
        let cocoaY = primaryScreenHeight - quartzRect.origin.y - quartzRect.height
        return NSRect(x: quartzRect.origin.x, y: cocoaY, width: quartzRect.width, height: quartzRect.height)
    }
}
