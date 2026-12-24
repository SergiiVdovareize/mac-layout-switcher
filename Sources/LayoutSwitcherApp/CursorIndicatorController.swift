import AppKit
import ApplicationServices
import SwiftUI

/// Non-activating, zero-latency floating pill HUD near the text caret (with smart fallback)
/// showing the exact same short code (`EN`, `UA`, etc.) as the menu bar indicator.
@MainActor
final class CursorIndicatorController {
    private let panel: NSPanel
    private let model = IndicatorModel()
    private var hideWorkItem: DispatchWorkItem?

    private final class IndicatorModel: ObservableObject {
        @Published var code: String = "EN"
    }

    private struct IndicatorPillView: View {
        @ObservedObject var model: IndicatorModel

        var body: some View {
            Text(model.code)
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(Color.accentColor)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(0.22), radius: 4, x: 0, y: 2)
                .padding(6)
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
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.contentView = contentView
        self.panel = p
    }

    func show(code: String) {
        hideWorkItem?.cancel()
        model.code = code

        if let hosting = panel.contentView as? NSHostingView<IndicatorPillView> {
            hosting.layoutSubtreeIfNeeded()
            let fitting = hosting.fittingSize
            panel.setContentSize(NSSize(width: max(48, fitting.width), height: max(32, fitting.height)))
        }

        let origin = computeOrigin(for: panel.frame.size)
        panel.setFrameOrigin(origin)
        panel.alphaValue = 1.0
        panel.orderFrontRegardless()

        let work = DispatchWorkItem { [weak self] in
            self?.fadeOut()
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.65, execute: work)
    }

    func hideImmediately() {
        hideWorkItem?.cancel()
        panel.orderOut(nil)
    }

    private func fadeOut() {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            panel.animator().alphaValue = 0.0
        } completionHandler: { [weak self] in
            Task { @MainActor in
                if self?.panel.alphaValue == 0.0 {
                    self?.panel.orderOut(nil)
                }
            }
        }
    }

    // MARK: - Caret & Fallback Positioning

    private func computeOrigin(for size: NSSize) -> NSPoint {
        if let caretRect = focusedCaretCocoaRect() {
            let x = caretRect.minX - 6
            let y = caretRect.maxY + 4
            return clampToScreen(NSPoint(x: x, y: y), size: size)
        }

        let mouse = NSEvent.mouseLocation
        return clampToScreen(NSPoint(x: mouse.x + 12, y: mouse.y + 14), size: size)
    }

    private func clampToScreen(_ point: NSPoint, size: NSSize) -> NSPoint {
        let targetScreen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main
        guard let visible = targetScreen?.visibleFrame else { return point }
        let clampedX = min(max(point.x, visible.minX + 4), visible.maxX - size.width - 4)
        let clampedY = min(max(point.y, visible.minY + 4), visible.maxY - size.height - 4)
        return NSPoint(x: clampedX, y: clampedY)
    }

    /// Queries the focused UI element's text caret bounds via Accessibility API.
    private func focusedCaretCocoaRect() -> NSRect? {
        let systemWide = AXUIElementCreateSystemWide()
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
              let focusedElement = focusedRef else {
            return nil
        }

        let element = focusedElement as! AXUIElement

        // 1. Exact text caret bounds via selected text range
        var rangeRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
           let rangeValue = rangeRef {
            var boundsRef: CFTypeRef?
            if AXUIElementCopyParameterizedAttributeValue(
                element,
                kAXBoundsForRangeParameterizedAttribute as CFString,
                rangeValue,
                &boundsRef
            ) == .success,
               let boundsValue = boundsRef,
               CFGetTypeID(boundsValue) == AXValueGetTypeID() {
                var quartzRect = CGRect.zero
                if AXValueGetValue(boundsValue as! AXValue, .cgRect, &quartzRect),
                   quartzRect.height > 0,
                   quartzRect.origin.x.isFinite,
                   quartzRect.origin.y.isFinite {
                    return quartzToCocoa(quartzRect)
                }
            }
        }

        // 2. Fallback to focused text field top-left if available
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posRef) == .success,
           AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeRef) == .success,
           let posVal = posRef, CFGetTypeID(posVal) == AXValueGetTypeID(),
           let sizeVal = sizeRef, CFGetTypeID(sizeVal) == AXValueGetTypeID() {
            var pos = CGPoint.zero
            var sz = CGSize.zero
            if AXValueGetValue(posVal as! AXValue, .cgPoint, &pos),
               AXValueGetValue(sizeVal as! AXValue, .cgSize, &sz),
               sz.width > 10, sz.height > 10 {
                // Place near top-left of the focused input element
                return quartzToCocoa(CGRect(x: pos.x + 8, y: pos.y + 8, width: 2, height: 16))
            }
        }

        return nil
    }

    private func quartzToCocoa(_ quartzRect: CGRect) -> NSRect? {
        guard let primaryScreenHeight = NSScreen.screens.first?.frame.height else {
            return nil
        }
        let cocoaY = primaryScreenHeight - quartzRect.origin.y - quartzRect.height
        return NSRect(x: quartzRect.origin.x, y: cocoaY, width: quartzRect.width, height: quartzRect.height)
    }
}
