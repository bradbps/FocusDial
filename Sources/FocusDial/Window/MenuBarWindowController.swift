import AppKit
import QuartzCore
import SwiftUI

@MainActor
final class MenuBarWindowController: NSObject {
    static let panelSize = NSSize(width: 348, height: 420)

    private let statusItem: NSStatusItem
    private let panel: FocusFloatingPanel
    private let hostingView: NSHostingView<MainContainerView>
    private let viewModel: TimerViewModel
    private let statsStore: StatsStore

    private(set) var isWindowVisible = false
    private var lastWindowOrigin: NSPoint?
    private var isAnimatingTransition = false
    private var activeTransitionOverlay: NSWindow?
    private var lastIconRenderTime: Date = .distantPast

    init(viewModel: TimerViewModel, statsStore: StatsStore) {
        self.viewModel = viewModel
        self.statsStore = statsStore
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        let rootView = MainContainerView(viewModel: viewModel, statsStore: statsStore)
        self.hostingView = NSHostingView(rootView: rootView)
        self.hostingView.frame = NSRect(origin: .zero, size: Self.panelSize)

        let initialRect = NSRect(origin: NSPoint(x: 400, y: 400), size: Self.panelSize)
        self.panel = FocusFloatingPanel(contentRect: initialRect)
        self.panel.contentView = self.hostingView

        super.init()

        configureStatusItem()
        bindViewModelCallbacks()
        renderStatusIcon(force: true)
    }

    func showInitialWindow() {
        let initialOrigin = computeDefaultOriginBelowStatusItem()
        lastWindowOrigin = initialOrigin
        panel.setFrame(NSRect(origin: initialOrigin, size: Self.panelSize), display: true)
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        isWindowVisible = true
    }

    func minimizeToStatusBar() {
        guard isWindowVisible, !isAnimatingTransition else { return }

        lastWindowOrigin = panel.frame.origin
        let startFrame = panel.frame
        let statusRect = statusItemScreenRect()
        let endFrame = NSRect(
            x: statusRect.midX - 11,
            y: statusRect.midY - 11,
            width: 22,
            height: 22
        )

        guard let snapshot = capturePanelSnapshot() else {
            panel.orderOut(nil)
            isWindowVisible = false
            return
        }

        isAnimatingTransition = true
        let overlay = makeTransitionOverlayWindow(frame: startFrame, image: snapshot)
        activeTransitionOverlay = overlay
        overlay.alphaValue = 1.0
        overlay.orderFrontRegardless()
        panel.orderOut(nil)

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.34
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.32, 0.0, 0.18, 1.0)
            overlay.animator().setFrame(endFrame, display: true)
            overlay.animator().alphaValue = 0.06
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                self?.finishMinimizeTransition()
            }
        })
    }

    func showFromStatusBar() {
        guard !isAnimatingTransition else { return }
        if isWindowVisible {
            panel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let targetOrigin = clampedOrigin(lastWindowOrigin ?? computeDefaultOriginBelowStatusItem())
        let targetFrame = NSRect(origin: targetOrigin, size: Self.panelSize)
        panel.setFrame(targetFrame, display: true)
        hostingView.layoutSubtreeIfNeeded()

        let statusRect = statusItemScreenRect()
        let startFrame = NSRect(
            x: statusRect.midX - 11,
            y: statusRect.midY - 11,
            width: 22,
            height: 22
        )

        guard let snapshot = capturePanelSnapshot() else {
            panel.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            isWindowVisible = true
            return
        }

        isAnimatingTransition = true
        let overlay = makeTransitionOverlayWindow(frame: startFrame, image: snapshot)
        activeTransitionOverlay = overlay
        overlay.alphaValue = 0.15
        overlay.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.28
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1.0, 0.3, 1.0)
            overlay.animator().setFrame(targetFrame, display: true)
            overlay.animator().alphaValue = 1.0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                self?.finishExpandTransition(targetFrame: targetFrame)
            }
        })
    }

    private func finishMinimizeTransition() {
        activeTransitionOverlay?.orderOut(nil)
        activeTransitionOverlay = nil
        isWindowVisible = false
        isAnimatingTransition = false
        renderStatusIcon(force: true)
    }

    private func finishExpandTransition(targetFrame: NSRect) {
        panel.setFrame(targetFrame, display: true)
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        activeTransitionOverlay?.orderOut(nil)
        activeTransitionOverlay = nil
        isWindowVisible = true
        isAnimatingTransition = false
    }

    // MARK: - Status Item Setup & Events

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(handleStatusBarClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.imagePosition = .imageLeading
        button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        button.toolTip = "FocusDial"
    }

    private func bindViewModelCallbacks() {
        viewModel.onRequestMinimizeToMenuBar = { [weak self] in
            self?.minimizeToStatusBar()
        }

        viewModel.onTimerCompleted = { [weak self] in
            guard let self else { return }
            self.renderStatusIcon(force: true)
            if !self.isWindowVisible {
                self.showFromStatusBar()
            } else {
                self.panel.makeKeyAndOrderFront(nil)
                NSApp.activate(ignoringOtherApps: true)
            }
        }

        viewModel.onStatusDidChange = { [weak self] in
            self?.renderStatusIcon(force: false)
        }
    }

    @objc private func handleStatusBarClick(_ sender: Any?) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showContextMenu()
            return
        }

        if isWindowVisible {
            minimizeToStatusBar()
        } else {
            showFromStatusBar()
        }
    }

    private func showContextMenu() {
        guard let button = statusItem.button else { return }
        let menu = NSMenu()

        let toggleItem = NSMenuItem(
            title: isWindowVisible ? "縮小至狀態欄" : "顯示 FocusDial",
            action: #selector(menuToggleWindow),
            keyEquivalent: ""
        )
        toggleItem.target = self
        menu.addItem(toggleItem)

        menu.addItem(.separator())

        switch viewModel.phase {
        case .idle:
            let startItem = NSMenuItem(title: "開始專注", action: #selector(menuStartOrPause), keyEquivalent: "")
            startItem.target = self
            menu.addItem(startItem)
        case .running:
            let pauseItem = NSMenuItem(title: "暫停專注", action: #selector(menuStartOrPause), keyEquivalent: "")
            pauseItem.target = self
            menu.addItem(pauseItem)

            let stopItem = NSMenuItem(title: "停止並重設", action: #selector(menuStop), keyEquivalent: "")
            stopItem.target = self
            menu.addItem(stopItem)
        case .paused:
            let resumeItem = NSMenuItem(title: "繼續專注", action: #selector(menuStartOrPause), keyEquivalent: "")
            resumeItem.target = self
            menu.addItem(resumeItem)

            let stopItem = NSMenuItem(title: "停止並重設", action: #selector(menuStop), keyEquivalent: "")
            stopItem.target = self
            menu.addItem(stopItem)
        case .ringing:
            let dismissItem = NSMenuItem(title: "停止提醒響鈴", action: #selector(menuStartOrPause), keyEquivalent: "")
            dismissItem.target = self
            menu.addItem(dismissItem)
        }

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "結束 FocusDial", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 5), in: button)
    }

    @objc private func menuToggleWindow() {
        if isWindowVisible {
            minimizeToStatusBar()
        } else {
            showFromStatusBar()
        }
    }

    @objc private func menuStartOrPause() {
        viewModel.togglePlayPause()
    }

    @objc private func menuStop() {
        viewModel.stopFocus()
    }

    @objc private func menuQuit() {
        viewModel.audioEngine.stopAll()
        NSApp.terminate(nil)
    }

    // MARK: - Dynamic Status Icon & Title

    private func renderStatusIcon(force: Bool) {
        guard let button = statusItem.button else { return }

        let now = Date()
        if !force && now.timeIntervalSince(lastIconRenderTime) < 0.2 {
            return
        }
        lastIconRenderTime = now

        let phase = viewModel.phase
        let maxSecs = Double(max(1, viewModel.settings.maxDurationSeconds))
        let fraction = min(max(viewModel.remainingSeconds / maxSecs, 0.0), 1.0)

        let iconSize = NSSize(width: 18, height: 18)
        let image = NSImage(size: iconSize, flipped: false) { rect in
            let ringRect = rect.insetBy(dx: 2.2, dy: 2.2)
            let ring = NSBezierPath(ovalIn: ringRect)
            ring.lineWidth = phase == .ringing ? 2.1 : 1.45
            NSColor.black.setStroke()
            ring.stroke()

            let center = NSPoint(x: rect.midX, y: rect.midY)

            switch phase {
            case .idle:
                let dotRadius: CGFloat = 2.3
                let dot = NSBezierPath(ovalIn: NSRect(
                    x: center.x - dotRadius,
                    y: center.y - dotRadius,
                    width: dotRadius * 2,
                    height: dotRadius * 2
                ))
                NSColor.black.setFill()
                dot.fill()

            case .running, .paused:
                let radius = (rect.width - 7.6) / 2.0
                let fillColor = phase == .paused
                    ? NSColor.black.withAlphaComponent(0.45)
                    : NSColor.black
                fillColor.setFill()

                if fraction >= 0.995 {
                    let full = NSBezierPath(ovalIn: NSRect(
                        x: center.x - radius,
                        y: center.y - radius,
                        width: radius * 2,
                        height: radius * 2
                    ))
                    full.fill()
                } else if fraction > 0.015 {
                    let wedge = NSBezierPath()
                    wedge.move(to: center)
                    wedge.appendArc(
                        withCenter: center,
                        radius: radius,
                        startAngle: 90.0,
                        endAngle: 90.0 - 360.0 * CGFloat(fraction),
                        clockwise: true
                    )
                    wedge.close()
                    wedge.fill()
                }

            case .ringing:
                let dotRadius: CGFloat = 3.2
                let dot = NSBezierPath(ovalIn: NSRect(
                    x: center.x - dotRadius,
                    y: center.y - dotRadius,
                    width: dotRadius * 2,
                    height: dotRadius * 2
                ))
                NSColor.black.setFill()
                dot.fill()
            }

            return true
        }
        image.isTemplate = true
        button.image = image

        if viewModel.settings.showMenuBarTimer && (phase == .running || phase == .paused) {
            let text = TimeFormatting.formatClockString(seconds: Int(ceil(viewModel.remainingSeconds)))
            button.title = " \(text)"
        } else {
            button.title = ""
        }
    }

    // MARK: - Window Geometry & Snapshot Helpers

    private func statusItemScreenRect() -> NSRect {
        if let button = statusItem.button, let win = button.window {
            let buttonInWindow = button.convert(button.bounds, to: nil)
            return win.convertToScreen(buttonInWindow)
        }
        if let screen = NSScreen.main {
            let frame = screen.visibleFrame
            return NSRect(x: frame.maxX - 180, y: frame.maxY, width: 28, height: 22)
        }
        return NSRect(x: 900, y: 800, width: 28, height: 22)
    }

    private func computeDefaultOriginBelowStatusItem() -> NSPoint {
        let statusRect = statusItemScreenRect()
        let x = statusRect.midX - Self.panelSize.width / 2.0
        let y = statusRect.minY - Self.panelSize.height - 10.0
        return clampedOrigin(NSPoint(x: x, y: y))
    }

    private func clampedOrigin(_ origin: NSPoint) -> NSPoint {
        let screenFrame = NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: origin.x + Self.panelSize.width / 2, y: origin.y + Self.panelSize.height / 2)) })?.visibleFrame
            ?? NSScreen.main?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1280, height: 800)

        let minX = screenFrame.minX + 12
        let maxX = max(minX, screenFrame.maxX - Self.panelSize.width - 12)
        let minY = screenFrame.minY + 12
        let maxY = max(minY, screenFrame.maxY - Self.panelSize.height - 8)

        return NSPoint(
            x: min(max(origin.x, minX), maxX),
            y: min(max(origin.y, minY), maxY)
        )
    }

    private func capturePanelSnapshot() -> NSImage? {
        hostingView.layoutSubtreeIfNeeded()
        let bounds = hostingView.bounds
        guard bounds.width > 0, bounds.height > 0,
              let rep = hostingView.bitmapImageRepForCachingDisplay(in: bounds) else {
            return nil
        }
        hostingView.cacheDisplay(in: bounds, to: rep)
        let image = NSImage(size: bounds.size)
        image.addRepresentation(rep)
        return image
    }

    private func makeTransitionOverlayWindow(frame: NSRect, image: NSImage) -> NSWindow {
        let overlay = NSWindow(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        overlay.isOpaque = false
        overlay.backgroundColor = .clear
        overlay.hasShadow = true
        overlay.level = .statusBar
        overlay.ignoresMouseEvents = true
        overlay.isReleasedWhenClosed = false

        let imageView = NSImageView(frame: NSRect(origin: .zero, size: frame.size))
        imageView.image = image
        imageView.imageScaling = .scaleAxesIndependently
        imageView.autoresizingMask = [.width, .height]
        imageView.wantsLayer = true
        imageView.layer?.cornerRadius = 24
        imageView.layer?.masksToBounds = true
        overlay.contentView = imageView

        return overlay
    }
}
