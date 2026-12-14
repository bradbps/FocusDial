import AppKit
import SwiftUI

struct VernierDialView: View {
    @ObservedObject var viewModel: TimerViewModel
    let palette: ThemePalette

    @State private var dragStartSeconds: Double?
    @State private var isHovered = false
    @StateObject private var scrollCoordinator = ScrollWheelCoordinator()

    private var maxSeconds: Double {
        Double(viewModel.settings.maxDurationSeconds)
    }

    private var isSecondScale: Bool {
        viewModel.settings.maxDurationSeconds < 60
    }

    private var pxPerSecond: CGFloat {
        isSecondScale ? 9.0 : (64.0 / 60.0)
    }

    var body: some View {
        ZStack {
            // Cylindrical metallic background
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(
                    LinearGradient(
                        stops: palette.dialStops,
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

            // Dynamic scale ticks & labels rendered smoothly at display refresh rate
            Canvas { context, size in
                drawScale(context: context, size: size)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            // Top and bottom inner metallic bevel shadow
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.32),
                            Color.clear,
                            Color.clear,
                            Color.black.opacity(0.38)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .allowsHitTesting(false)

            // Center fixed amber hairline & pointer
            VStack(spacing: 0) {
                TrianglePointer(pointingUp: false)
                    .fill(palette.amber)
                    .frame(width: 9, height: 6)
                Rectangle()
                    .fill(palette.amber)
                    .frame(width: 1.8)
                    .shadow(color: palette.amber.opacity(0.65), radius: 2, x: 0, y: 0)
                TrianglePointer(pointingUp: true)
                    .fill(palette.amber.opacity(0.85))
                    .frame(width: 7, height: 4)
            }
            .allowsHitTesting(false)

            // Outer recessed rim border
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.black.opacity(0.55), lineWidth: 1.2)
                .allowsHitTesting(false)
        }
        .frame(height: 62)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 1)
                .onChanged { value in
                    guard viewModel.phase != .ringing else { return }
                    if dragStartSeconds == nil {
                        dragStartSeconds = viewModel.remainingSeconds
                        viewModel.beginDialDrag()
                    }
                    if let start = dragStartSeconds {
                        let deltaSeconds = Double(-value.translation.width / pxPerSecond)
                        viewModel.updateDialSeconds(start + deltaSeconds)
                    }
                }
                .onEnded { _ in
                    dragStartSeconds = nil
                    viewModel.endDialDrag()
                }
        )
        .onHover { hovering in
            if hovering != isHovered {
                isHovered = hovering
                scrollCoordinator.setHovered(hovering)
                if hovering {
                    NSCursor.openHand.push()
                } else {
                    NSCursor.pop()
                }
            }
        }
        .onAppear {
            scrollCoordinator.setOnScroll { deltaX, deltaY in
                Task { @MainActor in
                    let rawDelta = abs(deltaX) > abs(deltaY) ? deltaX : deltaY
                    let stepScale = viewModel.settings.maxDurationSeconds < 60 ? 0.35 : 0.9
                    let deltaSeconds = Double(-rawDelta) * stepScale
                    viewModel.nudgeDialByScroll(deltaSeconds: deltaSeconds)
                }
            }
            scrollCoordinator.installMonitorIfNeeded()
        }
        .onDisappear {
            scrollCoordinator.removeMonitor()
            if isHovered {
                NSCursor.pop()
                isHovered = false
                scrollCoordinator.setHovered(false)
            }
        }
        .help("左右拖曳或滾輪調整倒數時間（上限 \(TimeFormatting.formatHumanDuration(seconds: viewModel.settings.maxDurationSeconds))）")
    }

    private func drawScale(context: GraphicsContext, size: CGSize) {
        let centerX = size.width / 2.0
        let remaining = viewModel.remainingSeconds
        let halfVisibleSeconds = Double(size.width / 2.0) / Double(pxPerSecond) + 12.0

        // Shade out-of-bounds zones (< 0 and > maxSeconds) so the custom ceiling is visually unmistakable
        let zeroX = centerX + CGFloat(0.0 - remaining) * pxPerSecond
        if zeroX > 0 {
            let leftDeadRect = CGRect(x: 0, y: 0, width: min(size.width, zeroX), height: size.height)
            context.fill(Path(leftDeadRect), with: .color(palette.dialDeadZone))
        }

        let maxX = centerX + CGFloat(maxSeconds - remaining) * pxPerSecond
        if maxX < size.width {
            let clampedStart = max(0, maxX)
            let rightDeadRect = CGRect(x: clampedStart, y: 0, width: size.width - clampedStart, height: size.height)
            context.fill(Path(rightDeadRect), with: .color(palette.dialDeadZone))
        }

        let minorStep: Int = isSecondScale ? 1 : 6
        let mediumStep: Int = isSecondScale ? 5 : 30
        let majorStep: Int = isSecondScale ? 5 : 60

        let minDrawSec = max(0, Int(floor((remaining - halfVisibleSeconds) / Double(minorStep))) * minorStep)
        let maxDrawSec = min(
            Int(floor(maxSeconds)),
            Int(ceil((remaining + halfVisibleSeconds) / Double(minorStep))) * minorStep
        )

        if minDrawSec <= maxDrawSec {
            var sec = minDrawSec
            while sec <= maxDrawSec {
                let x = centerX + CGFloat(Double(sec) - remaining) * pxPerSecond
                if x >= -24 && x <= size.width + 24 {
                    let isMajor = (sec % majorStep) == 0
                    let isMedium = !isMajor && (sec % mediumStep) == 0

                    let tickHeight: CGFloat = isMajor ? 22 : (isMedium ? 14 : 9)
                    let tickWidth: CGFloat = isMajor ? 1.5 : (isMedium ? 1.15 : 0.9)
                    let tickColor = isMajor ? palette.dialTickMajor : (isMedium ? palette.dialTickMedium : palette.dialTickMinor)

                    let tickRect = CGRect(
                        x: x - tickWidth / 2.0,
                        y: size.height - tickHeight - 3,
                        width: tickWidth,
                        height: tickHeight
                    )
                    context.fill(Path(tickRect), with: .color(tickColor))

                    if isMajor {
                        let labelText = isSecondScale ? "\(sec)s" : "\(sec / 60)"
                        let resolved = context.resolve(
                            Text(labelText)
                                .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                                .foregroundColor(palette.dialLabel)
                        )
                        context.draw(resolved, at: CGPoint(x: x, y: 18), anchor: .center)
                    }
                }
                sec += minorStep
            }
        }

        // Draw crisp amber boundary tick at exact maxSeconds ceiling
        if maxX >= -12 && maxX <= size.width + 12 {
            let capRect = CGRect(x: maxX - 1.25, y: 8, width: 2.5, height: size.height - 11)
            context.fill(Path(capRect), with: .color(palette.amber.opacity(0.95)))
        }
    }
}

private final class ScrollWheelCoordinator: ObservableObject {
    private var isHovered = false
    private var onScroll: ((CGFloat, CGFloat) -> Void)?
    private var monitor: Any?

    func setHovered(_ hovered: Bool) {
        isHovered = hovered
    }

    func setOnScroll(_ handler: @escaping (CGFloat, CGFloat) -> Void) {
        onScroll = handler
    }

    func installMonitorIfNeeded() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, self.isHovered else { return event }
            self.onScroll?(event.scrollingDeltaX, event.scrollingDeltaY)
            return nil
        }
    }

    func removeMonitor() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }

    deinit {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
    }
}
