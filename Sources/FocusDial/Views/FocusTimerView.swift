import SwiftUI

struct FocusTimerView: View {
    @ObservedObject var viewModel: TimerViewModel
    let palette: ThemePalette

    @Namespace private var actionMorph
    @State private var stopHover = false
    @State private var ringPulse = false

    private var statusDotColor: Color {
        if viewModel.isDraggingDial || viewModel.phase == .running || viewModel.phase == .ringing {
            return palette.amber
        }
        return palette.textTertiary
    }

    var body: some View {
        VStack(spacing: 14) {
            // Recessed physical display well
            VStack(spacing: 10) {
                HStack {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(statusDotColor)
                            .frame(width: 6, height: 6)
                            .shadow(
                                color: viewModel.phase == .running ? palette.amber.opacity(0.8) : .clear,
                                radius: 4
                            )
                        Text(viewModel.statusCode)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(palette.textSecondary)
                    }

                    Spacer()

                    Text(viewModel.cycleText)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(palette.textTertiary)
                }

                OdometerTimeView(
                    remainingSeconds: viewModel.remainingSeconds,
                    isDraggingDial: viewModel.isDraggingDial,
                    palette: palette,
                    onTapEdit: {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            viewModel.showSettings = false
                            viewModel.showTimeEditor.toggle()
                        }
                    }
                )
                .padding(.vertical, 2)

                VernierDialView(viewModel: viewModel, palette: palette)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(palette.wellBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(palette.wellBorder, lineWidth: 1)
                    )
            )

            // Status caption + 4-cycle progress dashes
            HStack(spacing: 8) {
                Text(viewModel.statusCaption)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(palette.textSecondary)
                    .lineLimit(1)

                Spacer()

                HStack(spacing: 4) {
                    ForEach(0..<4, id: \.self) { index in
                        let current = viewModel.settings.completedCyclesInSet
                        let isCompleted = index < current
                        let isActive = index == current && (viewModel.phase == .running || viewModel.phase == .paused)
                        Capsule()
                            .fill(
                                isActive
                                    ? palette.amber
                                    : (isCompleted ? palette.amber.opacity(0.55) : palette.textTertiary.opacity(0.32))
                            )
                            .frame(width: 12, height: 3.5)
                    }
                }
            }
            .padding(.horizontal, 4)

            // Tactile Spring-Morph action buttons (Start <-> Pause + Reset + Stop <-> Dismiss Alarm)
            actionBar
                .frame(height: 50)
        }
    }

    @ViewBuilder
    private var actionBar: some View {
        Group {
            switch viewModel.phase {
            case .idle:
                Button {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                        viewModel.startFocus()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(palette.amber)
                        Text("開始專注")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(palette.textPrimary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(TactileCapsuleBackground(palette: palette))
                }
                .buttonStyle(TactileScaleButtonStyle())
                .matchedGeometryEffect(id: "primaryActionButton", in: actionMorph)

            case .running, .paused:
                HStack(spacing: 10) {
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.80)) {
                            if viewModel.phase == .running {
                                viewModel.pauseFocus()
                            } else {
                                viewModel.resumeFocus()
                            }
                        }
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: viewModel.phase == .running ? "pause.fill" : "play.fill")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(viewModel.phase == .running ? palette.textPrimary : palette.amber)
                            Text(viewModel.phase == .running ? "暫停" : "繼續")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(palette.textPrimary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(TactileCapsuleBackground(palette: palette))
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                    .matchedGeometryEffect(id: "primaryActionButton", in: actionMorph)

                    Button {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.80)) {
                            viewModel.resetFocus()
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(palette.textPrimary)
                            .frame(width: 50, height: 50)
                            .background(TactileCircleBackground(palette: palette))
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                    .transition(.scale(scale: 0.35).combined(with: .opacity))
                    .help("重新開始本輪倒數")

                    Button {
                        stopHover = false
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                            viewModel.stopFocus()
                        }
                    } label: {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(stopHover ? palette.stopRed : palette.textSecondary)
                            .frame(width: 50, height: 50)
                            .background(
                                TactileCircleBackground(
                                    palette: palette,
                                    overrideFill: stopHover ? palette.stopSurface : nil,
                                    overrideBorder: stopHover ? palette.stopRed.opacity(0.45) : nil
                                )
                            )
                    }
                    .buttonStyle(TactileScaleButtonStyle())
                    .onHover { hovering in
                        withAnimation(.easeInOut(duration: 0.16)) {
                            stopHover = hovering
                        }
                    }
                    .transition(.scale(scale: 0.35).combined(with: .opacity))
                    .help("停止並返回待機")
                }

            case .ringing:
                Button {
                    ringPulse = false
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                        viewModel.dismissAlarm()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "bell.slash.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(Color.black)
                        Text("停止提醒")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Color.black)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [palette.amber, palette.amber.opacity(0.84)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                            )
                            .shadow(
                                color: palette.amber.opacity(ringPulse ? 0.65 : 0.25),
                                radius: ringPulse ? 14 : 6
                            )
                    )
                }
                .buttonStyle(TactileScaleButtonStyle())
                .matchedGeometryEffect(id: "primaryActionButton", in: actionMorph)
                .onAppear {
                    withAnimation(.easeInOut(duration: 0.75).repeatForever(autoreverses: true)) {
                        ringPulse = true
                    }
                }
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.78), value: viewModel.phase)
    }
}

private struct TactileCapsuleBackground: View {
    let palette: ThemePalette

    var body: some View {
        Capsule()
            .fill(
                LinearGradient(
                    colors: [palette.buttonTop, palette.buttonBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(
                Capsule()
                    .strokeBorder(palette.buttonBorder, lineWidth: 1)
            )
            .overlay(
                Capsule()
                    .stroke(palette.buttonHighlight, lineWidth: 0.8)
                    .blur(radius: 0.5)
                    .padding(1)
                    .mask(
                        LinearGradient(
                            colors: [.white, .clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
            )
            .shadow(color: Color.black.opacity(0.28), radius: 5, x: 0, y: 3)
    }
}

private struct TactileCircleBackground: View {
    let palette: ThemePalette
    var overrideFill: Color? = nil
    var overrideBorder: Color? = nil

    var body: some View {
        Circle()
            .fill(
                overrideFill.map { LinearGradient(colors: [$0, $0], startPoint: .top, endPoint: .bottom) }
                    ?? LinearGradient(colors: [palette.buttonTop, palette.buttonBottom], startPoint: .top, endPoint: .bottom)
            )
            .overlay(
                Circle()
                    .strokeBorder(overrideBorder ?? palette.buttonBorder, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.25), radius: 4, x: 0, y: 2)
    }
}

private struct TactileScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
