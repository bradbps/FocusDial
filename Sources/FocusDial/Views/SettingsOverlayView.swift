import AppKit
import SwiftUI

struct SettingsOverlayView: View {
    @ObservedObject var viewModel: TimerViewModel
    let palette: ThemePalette

    private var volumePercent: Int {
        Int(round(viewModel.settings.masterVolume * 100))
    }

    private var speakerIconName: String {
        let v = viewModel.settings.masterVolume
        if v <= 0.01 { return "speaker.slash.fill" }
        if v < 0.45 { return "speaker.wave.1.fill" }
        return "speaker.wave.2.fill"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 1. Master volume slider (Timer.mp4 aesthetic)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Image(systemName: speakerIconName)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(palette.textSecondary)
                        .frame(width: 18)

                    TactileVolumeSlider(
                        value: Binding(
                            get: { Double(viewModel.settings.masterVolume) },
                            set: { viewModel.settings.masterVolume = Float($0) }
                        ),
                        palette: palette
                    )
                    .frame(height: 20)

                    Text("\(volumePercent)%")
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(palette.textSecondary)
                        .frame(width: 38, alignment: .trailing)
                }
            }

            Rectangle().fill(palette.surfaceBorder).frame(height: 1)

            // 2. Background Music toggle + 5 track selector + preview
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text("倒數背景配樂")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(palette.textPrimary)
                    Spacer()
                    CompactAmberSwitch(
                        isOn: $viewModel.settings.bgmEnabled,
                        palette: palette
                    )
                }

                HStack(spacing: 6) {
                    Menu {
                        ForEach(BGMTrack.allCases) { track in
                            Button {
                                viewModel.settings.selectedBGM = track
                            } label: {
                                HStack {
                                    Text("\(track.title) (\(track.subtitle))")
                                    if viewModel.settings.selectedBGM == track {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Text(viewModel.settings.selectedBGM.title)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(palette.textPrimary)
                            Text("· \(viewModel.settings.selectedBGM.subtitle)")
                                .font(.system(size: 10.5))
                                .foregroundColor(palette.textTertiary)
                                .lineLimit(1)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(palette.textSecondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(palette.wellBackground)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(palette.surfaceBorder, lineWidth: 1)
                                )
                        )
                    }
                    .menuStyle(.borderlessButton)
                    .opacity(viewModel.settings.bgmEnabled ? 1.0 : 0.55)

                    Button {
                        viewModel.previewBGM(viewModel.settings.selectedBGM)
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(palette.amber)
                            .frame(width: 28, height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(palette.wellBackground)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(palette.surfaceBorder, lineWidth: 1)
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .help("試聽所選背景配樂")
                }
            }

            // 3. Completion Alarm selector + preview
            VStack(alignment: .leading, spacing: 7) {
                Text("完成提醒聲響")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(palette.textPrimary)

                HStack(spacing: 6) {
                    Menu {
                        ForEach(AlarmSound.allCases) { sound in
                            Button {
                                viewModel.settings.selectedAlarm = sound
                            } label: {
                                HStack {
                                    Text("\(sound.title) (\(sound.subtitle))")
                                    if viewModel.settings.selectedAlarm == sound {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Text(viewModel.settings.selectedAlarm.title)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(palette.textPrimary)
                            Text("· \(viewModel.settings.selectedAlarm.subtitle)")
                                .font(.system(size: 10.5))
                                .foregroundColor(palette.textTertiary)
                                .lineLimit(1)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(palette.textSecondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(palette.wellBackground)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(palette.surfaceBorder, lineWidth: 1)
                                )
                        )
                    }
                    .menuStyle(.borderlessButton)

                    Button {
                        viewModel.previewAlarm(viewModel.settings.selectedAlarm)
                    } label: {
                        Image(systemName: "bell.fill")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(palette.amber)
                            .frame(width: 28, height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(palette.wellBackground)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(palette.surfaceBorder, lineWidth: 1)
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .help("試聽完成提醒聲響")
                }
            }

            // 4. Menu Bar Timer text toggle
            HStack {
                Text("狀態欄顯示剩餘時間")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(palette.textPrimary)
                Spacer()
                CompactAmberSwitch(
                    isOn: $viewModel.settings.showMenuBarTimer,
                    palette: palette
                )
            }

            Rectangle().fill(palette.surfaceBorder).frame(height: 1)

            // 5. Bottom action row: Theme toggle | Quit
            HStack(spacing: 8) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        viewModel.settings.theme = viewModel.settings.theme.toggled
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: viewModel.settings.theme == .dark ? "moon.fill" : "sun.max.fill")
                            .font(.system(size: 11, weight: .semibold))
                        Text(viewModel.settings.theme.label)
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(palette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(palette.textPrimary.opacity(0.07))
                    )
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.audioEngine.stopAll()
                    NSApp.terminate(nil)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "power")
                            .font(.system(size: 11, weight: .semibold))
                        Text("結束")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(palette.textPrimary.opacity(0.07))
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(width: 306)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(palette.surfaceElevated)
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(palette.surfaceBorder, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.48), radius: 22, x: 0, y: 12)
        )
    }
}

private struct TactileVolumeSlider: View {
    @Binding var value: Double
    let palette: ThemePalette

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let thumbSize: CGFloat = 14
            let usableWidth = max(1, width - thumbSize)
            let clamped = min(max(value, 0.0), 1.0)
            let thumbX = clamped * usableWidth

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(palette.textPrimary.opacity(0.14))
                    .frame(height: 5)

                Capsule()
                    .fill(palette.amber)
                    .frame(width: thumbX + thumbSize / 2, height: 5)

                Circle()
                    .fill(Color.white)
                    .frame(width: thumbSize, height: thumbSize)
                    .shadow(color: Color.black.opacity(0.35), radius: 2, x: 0, y: 1)
                    .offset(x: thumbX)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        let ratio = (gesture.location.x - thumbSize / 2) / usableWidth
                        value = min(max(ratio, 0.0), 1.0)
                    }
            )
        }
    }
}

private struct CompactAmberSwitch: View {
    @Binding var isOn: Bool
    let palette: ThemePalette

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.25, dampingFraction: 0.78)) {
                isOn.toggle()
            }
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? palette.amber : palette.textPrimary.opacity(0.14))
                    .frame(width: 34, height: 19)

                Circle()
                    .fill(Color.white)
                    .frame(width: 15, height: 15)
                    .padding(2)
                    .shadow(color: Color.black.opacity(0.25), radius: 1, x: 0, y: 1)
            }
        }
        .buttonStyle(.plain)
    }
}
