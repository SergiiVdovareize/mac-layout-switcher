import AppKit
import ApplicationServices
import LayoutSwitcherCore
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
                    Capsule()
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
                Capsule().fill(Color.accentColor)
            case .glass:
                Capsule().fill(.ultraThinMaterial)
            case .dark:
                Capsule().fill(Color(NSColor(white: 0.14, alpha: 0.94)))
            case .light:
                Capsule().fill(Color(NSColor(white: 0.97, alpha: 0.96)))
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
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.contentView = contentView
        self.panel = p
    }

    func show(code: String, settings: SwitcherSettings) {
        hideWorkItem?.cancel()
        model.code = code
        model.style = settings.cursorIndicatorStyle
        model.size = settings.cursorIndicatorSize

        if let hosting = panel.contentView as? NSHostingView<IndicatorPillView> {
            hosting.layoutSubtreeIfNeeded()
            let fitting = hosting.fittingSize
            panel.setContentSize(NSSize(width: max(42, fitting.width), height: max(28, fitting.height)))
        }

        let origin = computeOrigin(for: panel.frame.size, position: settings.cursorIndicatorPosition)
        panel.setFrameOrigin(origin)
        panel.alphaValue = 1.0
        panel.orderFrontRegardless()

        let work = DispatchWorkItem { [weak self] in
            self?.fadeOut()
        }
        hideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + settings.cursorIndicatorDurationSeconds, execute: work)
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

    private func computeOrigin(for size: NSSize, position: CursorIndicatorPosition) -> NSPoint {
        if let caretRect = focusedCaretCocoaRect() {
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
