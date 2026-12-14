import SwiftUI

struct MainContainerView: View {
    @ObservedObject var viewModel: TimerViewModel
    @ObservedObject var statsStore: StatsStore

    @Namespace private var tabNamespace
    @State private var closeHovered = false
    @State private var settingsHovered = false

    private var palette: ThemePalette {
        ThemePalette.forTheme(viewModel.settings.theme)
    }

    var body: some View {
        ZStack(alignment: .top) {
            // Outer industrial housing
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [palette.housingTop, palette.housingBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(palette.housingBorder, lineWidth: 1)
                )

            VStack(spacing: 12) {
                topBar

                ZStack {
                    if viewModel.activeTab == .focus {
                        FocusTimerView(viewModel: viewModel, palette: palette)
                            .transition(.asymmetric(
                                insertion: .move(edge: .leading).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            ))
                    } else {
                        StatsView(statsStore: statsStore, palette: palette)
                            .transition(.asymmetric(
                                insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .move(edge: .trailing).combined(with: .opacity)
                            ))
                    }
                }
                .animation(.spring(response: 0.34, dampingFraction: 0.84), value: viewModel.activeTab)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 16)

            // Custom Time Upper-Limit Bubble Overlay
            if viewModel.showTimeEditor {
                Color.black.opacity(0.28)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .onTapGesture {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            viewModel.showTimeEditor = false
                        }
                    }
                    .transition(.opacity)

                CustomTimeBubbleView(viewModel: viewModel, palette: palette)
                    .padding(.top, 134)
                    .transition(.scale(scale: 0.92, anchor: .top).combined(with: .opacity))
            }

            // Settings Popover Overlay
            if viewModel.showSettings {
                Color.black.opacity(0.25)
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .onTapGesture {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            viewModel.showSettings = false
                        }
                    }
                    .transition(.opacity)

                HStack {
                    Spacer()
                    SettingsOverlayView(viewModel: viewModel, palette: palette)
                }
                .padding(.top, 52)
                .padding(.trailing, 14)
                .transition(.scale(scale: 0.92, anchor: .topTrailing).combined(with: .opacity))
            }
        }
        .frame(width: 348, height: 420)
        .preferredColorScheme(palette.colorScheme)
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            // Sliding Segmented Tab Capsule
            HStack(spacing: 2) {
                ForEach(AppTab.allCases) { tab in
                    let isSelected = viewModel.activeTab == tab
                    Button {
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                            viewModel.showSettings = false
                            viewModel.showTimeEditor = false
                            viewModel.activeTab = tab
                        }
                    } label: {
                        Text(tab.title)
                            .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                            .foregroundColor(isSelected ? palette.textPrimary : palette.textSecondary)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 6)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [palette.pillThumbTop, palette.pillThumbBottom],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .overlay(
                                            Capsule()
                                                .strokeBorder(palette.buttonBorder, lineWidth: 0.8)
                                        )
                                        .matchedGeometryEffect(id: "activeTabPill", in: tabNamespace)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(
                Capsule()
                    .fill(palette.pillTrack)
                    .overlay(
                        Capsule()
                            .strokeBorder(palette.wellBorder, lineWidth: 1)
                    )
            )

            // Dedicated empty-strip window drag handle
            WindowDragHandle()
                .frame(maxWidth: .infinity, maxHeight: 30)

            // Settings gear / sliders button
            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                    viewModel.showTimeEditor = false
                    viewModel.showSettings.toggle()
                }
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(viewModel.showSettings ? palette.amber : palette.textSecondary)
                    .frame(width: 30, height: 30)
                    .background(
                        Circle()
                            .fill(
                                viewModel.showSettings
                                    ? palette.amber.opacity(0.16)
                                    : palette.textPrimary.opacity(settingsHovered ? 0.11 : 0.06)
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(palette.surfaceBorder, lineWidth: 0.8)
                            )
                    )
            }
            .buttonStyle(.plain)
            .onHover { settingsHovered = $0 }
            .help("設定與音效")

            // Close (x) button -> Shrinks window into Menu Bar status icon
            Button {
                viewModel.requestMinimizeToMenuBar()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(closeHovered ? palette.textPrimary : palette.textSecondary)
                    .frame(width: 30, height: 30)
                    .background(
                        Circle()
                            .fill(palette.textPrimary.opacity(closeHovered ? 0.14 : 0.06))
                            .overlay(
                                Circle()
                                    .strokeBorder(palette.surfaceBorder, lineWidth: 0.8)
                            )
                    )
            }
            .buttonStyle(.plain)
            .onHover { closeHovered = $0 }
            .help("縮小至狀態欄圖示")
        }
        .frame(height: 34)
    }
}
