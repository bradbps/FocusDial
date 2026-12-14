import SwiftUI

struct OdometerTimeView: View {
    let remainingSeconds: Double
    let isDraggingDial: Bool
    let palette: ThemePalette
    let onTapEdit: () -> Void

    @State private var isHovered = false

    private var displayString: String {
        let total = max(0, Int(ceil(remainingSeconds)))
        return TimeFormatting.formatClockString(seconds: total)
    }

    private var digitFontSize: CGFloat {
        displayString.count > 5 ? 39 : 48
    }

    var body: some View {
        let chars = Array(displayString)

        Button(action: onTapEdit) {
            HStack(spacing: 1) {
                ForEach(Array(chars.enumerated()), id: \.offset) { index, ch in
                    OdometerCharacter(
                        character: String(ch),
                        fontSize: digitFontSize,
                        animate: !isDraggingDial,
                        palette: palette
                    )
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isHovered ? palette.textPrimary.opacity(0.06) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        isHovered ? palette.amber.opacity(0.35) : Color.clear,
                        lineWidth: 1
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovered = hovering
            }
        }
        .help("點擊自訂計時上限時間")
    }
}

private struct OdometerCharacter: View {
    let character: String
    let fontSize: CGFloat
    let animate: Bool
    let palette: ThemePalette

    private var isColon: Bool { character == ":" }

    var body: some View {
        let width: CGFloat = isColon ? fontSize * 0.34 : fontSize * 0.62
        let height: CGFloat = fontSize * 1.18

        ZStack {
            if isColon {
                Text(":")
                    .font(.system(size: fontSize * 0.92, weight: .regular, design: .rounded))
                    .foregroundColor(palette.textSecondary)
                    .offset(y: -2)
            } else {
                Text(character)
                    .id(character)
                    .font(.system(size: fontSize, weight: .medium, design: .rounded).monospacedDigit())
                    .foregroundColor(palette.textPrimary)
                    .transition(
                        .asymmetric(
                            insertion: .move(edge: .top).combined(with: .opacity),
                            removal: .move(edge: .bottom).combined(with: .opacity)
                        )
                    )
            }
        }
        .frame(width: width, height: height)
        .clipped()
        .animation(animate ? .spring(response: 0.30, dampingFraction: 0.84) : nil, value: character)
    }
}

// MARK: - Custom Upper-Limit Time Input Bubble

struct CustomTimeBubbleView: View {
    @ObservedObject var viewModel: TimerViewModel
    let palette: ThemePalette

    @State private var hoursText: String = "0"
    @State private var minutesText: String = "25"
    @State private var secondsText: String = "0"

    private let presetsMinutes: [Int] = [5, 15, 25, 45, 60]

    var body: some View {
        VStack(spacing: 12) {
            // Caret arrow pointing up toward the odometer digits
            TrianglePointer(pointingUp: true)
                .fill(palette.surfaceElevated)
                .frame(width: 14, height: 7)
                .overlay(
                    TrianglePointer(pointingUp: true)
                        .stroke(palette.surfaceBorder, lineWidth: 1)
                )
                .offset(y: 7)
                .zIndex(1)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("自訂時間與轉盤上限")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                    Spacer()
                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            viewModel.showTimeEditor = false
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(palette.textSecondary)
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(palette.textPrimary.opacity(0.07)))
                    }
                    .buttonStyle(.plain)
                }

                // H / M / S independent fields
                HStack(spacing: 8) {
                    hmsField(title: "時", text: $hoursText, maxValue: 9)
                    Text(":")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(palette.textTertiary)
                        .padding(.bottom, 14)
                    hmsField(title: "分", text: $minutesText, maxValue: 59)
                    Text(":")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(palette.textTertiary)
                        .padding(.bottom, 14)
                    hmsField(title: "秒", text: $secondsText, maxValue: 59)
                }

                // Quick presets
                VStack(alignment: .leading, spacing: 6) {
                    Text("快速上限")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(palette.textTertiary)

                    HStack(spacing: 6) {
                        ForEach(presetsMinutes, id: \.self) { mins in
                            Button {
                                applyPreset(minutes: mins)
                            } label: {
                                Text("\(mins)m")
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundColor(isCurrentPreset(mins) ? Color.black : palette.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(isCurrentPreset(mins) ? palette.amber : palette.textPrimary.opacity(0.08))
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                HStack(spacing: 8) {
                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            viewModel.showTimeEditor = false
                        }
                    } label: {
                        Text("取消")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(palette.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(palette.textPrimary.opacity(0.07))
                            )
                    }
                    .buttonStyle(.plain)

                    Button {
                        applyManualInput()
                    } label: {
                        Text("套用上限")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Color.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(palette.amber)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(14)
            .frame(width: 288)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(palette.surfaceElevated)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(palette.surfaceBorder, lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.45), radius: 18, x: 0, y: 10)
            )
        }
        .onAppear {
            let parts = TimeFormatting.splitHMS(seconds: viewModel.settings.maxDurationSeconds)
            hoursText = "\(parts.hours)"
            minutesText = String(format: "%02d", parts.minutes)
            secondsText = String(format: "%02d", parts.seconds)
        }
    }

    private func hmsField(title: String, text: Binding<String>, maxValue: Int) -> some View {
        VStack(spacing: 4) {
            TextField("0", text: text)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.center)
                .font(.system(size: 17, weight: .semibold, design: .monospaced))
                .foregroundColor(palette.textPrimary)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(palette.wellBackground)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(palette.surfaceBorder, lineWidth: 1)
                        )
                )
                .onChange(of: text.wrappedValue) { newVal in
                    let digitsOnly = String(newVal.filter(\.isNumber).prefix(2))
                    if digitsOnly != newVal {
                        text.wrappedValue = digitsOnly
                        return
                    }
                    if let num = Int(digitsOnly), num > maxValue {
                        text.wrappedValue = "\(maxValue)"
                    }
                }
                .onSubmit {
                    applyManualInput()
                }

            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(palette.textSecondary)
        }
    }

    private func isCurrentPreset(_ mins: Int) -> Bool {
        viewModel.settings.maxDurationSeconds == mins * 60
    }

    private func applyPreset(minutes: Int) {
        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
            viewModel.applyCustomMaxDuration(hours: minutes / 60, minutes: minutes % 60, seconds: 0)
        }
    }

    private func applyManualInput() {
        let h = Int(hoursText) ?? 0
        let m = Int(minutesText) ?? 0
        let s = Int(secondsText) ?? 0
        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
            viewModel.applyCustomMaxDuration(hours: h, minutes: m, seconds: s)
        }
    }
}

struct TrianglePointer: Shape {
    var pointingUp: Bool = false

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if pointingUp {
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        } else {
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}
