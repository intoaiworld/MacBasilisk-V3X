// SPDX-License-Identifier: GPL-2.0-or-later
// Modified for MacBasilisk V3X by liuru96 on 2026-12-22.
import AppKit

/// A transparent borderless window has no popover frame or background blur
/// beyond the SwiftUI silhouette. Keep the top edge pinned while rows expand.
@MainActor
final class DashboardPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    var onDismiss: (() -> Void)?
    private var sizeObservation: NSKeyValueObservation?
    private var clickMonitor: Any?
    private weak var anchor: NSView?

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 390, height: 625),
                   styleMask: [.borderless], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        hidesOnDeactivate = false
        collectionBehavior = [.transient, .fullScreenAuxiliary]
    }

    func present(_ host: NSViewController, from button: NSView) {
        anchor = button
        contentViewController = host
        sizeObservation = host.observe(\.preferredContentSize, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async { self?.fit() }
        }
        fit()
        makeKeyAndOrderFront(nil)
        DispatchQueue.main.async { [weak self] in self?.fit() }
        clickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] event in
            MainActor.assumeIsolated {
                if let self, event.window !== self, event.window !== self.anchor?.window,
                   event.window?.parent !== self { self.dismiss() }
            }
            return event
        }
    }

    private func fit() {
        guard let button = anchor, let window = button.window, let screen = window.screen,
              let host = contentViewController else { return }
        let rect = window.convertToScreen(button.convert(button.bounds, to: nil))
        let bounds = screen.visibleFrame.insetBy(dx: 6, dy: 6)
        let size = host.preferredContentSize
        guard size.width > 0, size.height > 0 else { return }
        let top = min(rect.minY - 5, bounds.maxY)
        let h = min(ceil(size.height), top - bounds.minY)
        let w = ceil(size.width)
        let x = min(max(bounds.minX, round(rect.midX - w / 2)), bounds.maxX - w)
        let next = NSRect(x: x, y: top - h, width: w, height: h)
        if next != frame { setFrame(next, display: true); invalidateShadow() }
    }

    override func cancelOperation(_ sender: Any?) { dismiss() }

    func dismiss() {
        guard isVisible else { return }
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
        sizeObservation = nil
        orderOut(nil)
        contentViewController = nil
        onDismiss?()
    }
}

import SwiftUI

/// Give the compositor the actual curved blur boundary, not a rectangular
/// backing surface hidden by a SwiftUI clip.
struct DashboardGlass: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let effect = NSVisualEffectView()
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active
        let mask = NSImage(size: NSSize(width: 64, height: 64), flipped: false) { rect in
            NSColor.white.setFill()
            NSBezierPath(roundedRect: rect.insetBy(dx: 1, dy: 1), xRadius: 30, yRadius: 30).fill()
            return true
        }
        mask.capInsets = NSEdgeInsets(top: 31, left: 31, bottom: 31, right: 31)
        mask.resizingMode = .stretch
        effect.maskImage = mask
        return effect
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
