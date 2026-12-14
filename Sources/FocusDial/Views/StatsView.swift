import SwiftUI

struct StatsView: View {
    @ObservedObject var statsStore: StatsStore
    let palette: ThemePalette

    @State private var weekOffset: Int = 0
    @State private var hoveredCell: (row: Int, col: Int)?

    var body: some View {
        let summary = statsStore.weekSummary(weekOffset: weekOffset)

        VStack(alignment: .leading, spacing: 14) {
            // Top summary + week switcher
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(headlineDurationText(summary: summary))
                        .font(.system(size: 27, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundColor(palette.textPrimary)

                    HStack(spacing: 5) {
                        if let hovered = hoveredCell {
                            Circle()
                                .fill(palette.amber)
                                .frame(width: 5, height: 5)
                            Text("\(StatsStore.weekdayFullLabels[hovered.col]) · \(DayPeriod.allCases[hovered.row].title)")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(palette.textSecondary)
                        } else {
                            Text("\(summary.sessionCount) 次專注完成")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(palette.textSecondary)
                        }
                    }
                }

                Spacer()

                HStack(spacing: 6) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            weekOffset -= 1
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(palette.textSecondary)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(palette.textPrimary.opacity(0.06)))
                    }
                    .buttonStyle(.plain)

                    Text(summary.dateRangeLabel)
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundColor(palette.textSecondary)
                        .frame(minWidth: 74)

                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            if weekOffset < 0 {
                                weekOffset += 1
                            }
                        }
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(weekOffset < 0 ? palette.textSecondary : palette.textTertiary.opacity(0.45))
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(palette.textPrimary.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                    .disabled(weekOffset >= 0)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 2)

            // Recessed 3x7 emerald heatmap grid
            VStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { row in
                    HStack(spacing: 6) {
                        Text(DayPeriod.allCases[row].title)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(palette.textTertiary)
                            .frame(width: 28, alignment: .leading)

                        ForEach(0..<7, id: \.self) { col in
                            let seconds = summary.grid[row][col]
                            let isHovered = hoveredCell?.row == row && hoveredCell?.col == col

                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(cellColor(forSeconds: seconds))
                                .frame(width: 30, height: 30)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .strokeBorder(
                                            isHovered ? palette.amber : Color.clear,
                                            lineWidth: 1.5
                                        )
                                )
                                .onHover { inside in
                                    if inside {
                                        hoveredCell = (row, col)
                                    } else if hoveredCell?.row == row && hoveredCell?.col == col {
                                        hoveredCell = nil
                                    }
                                }
                        }
                    }
                }

                // Weekday headers + today amber marker dot
                HStack(spacing: 6) {
                    Spacer().frame(width: 28)

                    ForEach(0..<7, id: \.self) { col in
                        VStack(spacing: 3) {
                            Text(StatsStore.weekdayLabels[col])
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(
                                    summary.todayColumnIndex == col ? palette.textPrimary : palette.textTertiary
                                )

                            Circle()
                                .fill(summary.todayColumnIndex == col ? palette.amber : Color.clear)
                                .frame(width: 4, height: 4)
                        }
                        .frame(width: 30)
                    }
                }
                .padding(.top, 2)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(palette.wellBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(palette.wellBorder, lineWidth: 1)
                    )
            )

            // Footer peak day & active day count
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(palette.amber)
                        .frame(width: 6, height: 6)
                    if let peakDay = summary.peakDayLabel {
                        Text("最高 · \(peakDay) \(TimeFormatting.formatStatsDuration(seconds: summary.peakDaySeconds))")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(palette.textSecondary)
                    } else {
                        Text("尚無本週專注紀錄")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(palette.textTertiary)
                    }
                }

                Spacer()

                Text("活躍 \(summary.activeDays) / 7 天")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(palette.textTertiary)
            }
            .padding(.horizontal, 4)
        }
    }

    private func headlineDurationText(summary: WeekSummary) -> String {
        if let hovered = hoveredCell {
            let secs = summary.grid[hovered.row][hovered.col]
            return TimeFormatting.formatStatsDuration(seconds: secs)
        }
        return TimeFormatting.formatStatsDuration(seconds: summary.totalSeconds)
    }

    private func cellColor(forSeconds seconds: Int) -> Color {
        if seconds <= 0 {
            return palette.heatmapEmpty
        } else if seconds < 1500 {
            return palette.heatmapLevels[0]
        } else if seconds < 3000 {
            return palette.heatmapLevels[1]
        } else if seconds < 5400 {
            return palette.heatmapLevels[2]
        } else {
            return palette.heatmapLevels[3]
        }
    }
}
