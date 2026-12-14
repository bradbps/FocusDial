import Foundation
import Combine

struct WeekSummary: Equatable {
    let dateRangeLabel: String
    let totalSeconds: Int
    let sessionCount: Int
    /// 3 rows (AM, PM, EVE) x 7 columns (Mon..Sun) in seconds
    let grid: [[Int]]
    let peakDayIndex: Int?
    let peakDayLabel: String?
    let peakDaySeconds: Int
    let activeDays: Int
    let todayColumnIndex: Int?
}

@MainActor
final class StatsStore: ObservableObject {
    @Published private(set) var sessions: [FocusSession] = []

    private let fileURL: URL
    private let calendar: Calendar

    static let weekdayLabels = ["一", "二", "三", "四", "五", "六", "日"]
    static let weekdayFullLabels = ["週一", "週二", "週三", "週四", "週五", "週六", "週日"]

    init(fileURL: URL? = nil, calendar: Calendar? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            self.fileURL = appSupport
                .appendingPathComponent("FocusDial", isDirectory: true)
                .appendingPathComponent("sessions.json")
        }

        var cal = calendar ?? Calendar(identifier: .gregorian)
        cal.firstWeekday = 2 // Monday
        cal.minimumDaysInFirstWeek = 4
        self.calendar = cal

        load()
    }

    func recordSession(durationSeconds: Int, at date: Date = Date()) {
        let clamped = max(1, durationSeconds)
        let session = FocusSession(completedAt: date, durationSeconds: clamped)
        sessions.append(session)
        save()
    }

    func clearAll() {
        sessions.removeAll()
        save()
    }

    func weekSummary(weekOffset: Int, referenceDate: Date = Date()) -> WeekSummary {
        let baseStart = startOfWeek(for: referenceDate)
        let weekStart = calendar.date(byAdding: .day, value: weekOffset * 7, to: baseStart) ?? baseStart
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart.addingTimeInterval(7 * 86400)
        let inclusiveEnd = calendar.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart.addingTimeInterval(6 * 86400)

        var grid = Array(repeating: Array(repeating: 0, count: 7), count: 3)
        var totalSeconds = 0
        var sessionCount = 0

        for session in sessions {
            guard session.completedAt >= weekStart && session.completedAt < weekEnd else { continue }
            let dayDelta = calendar.dateComponents([.day], from: weekStart, to: calendar.startOfDay(for: session.completedAt)).day ?? 0
            guard dayDelta >= 0 && dayDelta < 7 else { continue }

            let hour = calendar.component(.hour, from: session.completedAt)
            let period = DayPeriod.from(hour: hour)

            grid[period.rowIndex][dayDelta] += session.durationSeconds
            totalSeconds += session.durationSeconds
            sessionCount += 1
        }

        var dayTotals = Array(repeating: 0, count: 7)
        var activeDays = 0
        var peakDayIndex: Int?
        var peakDaySeconds = 0

        for col in 0..<7 {
            let sum = grid[0][col] + grid[1][col] + grid[2][col]
            dayTotals[col] = sum
            if sum > 0 {
                activeDays += 1
                if sum > peakDaySeconds {
                    peakDaySeconds = sum
                    peakDayIndex = col
                }
            }
        }

        let todayStart = calendar.startOfDay(for: referenceDate)
        var todayColumnIndex: Int?
        if todayStart >= weekStart && todayStart < weekEnd {
            let diff = calendar.dateComponents([.day], from: weekStart, to: todayStart).day
            if let diff, diff >= 0, diff < 7 {
                todayColumnIndex = diff
            }
        }

        return WeekSummary(
            dateRangeLabel: formatDateRange(start: weekStart, end: inclusiveEnd),
            totalSeconds: totalSeconds,
            sessionCount: sessionCount,
            grid: grid,
            peakDayIndex: peakDayIndex,
            peakDayLabel: peakDayIndex.map { Self.weekdayFullLabels[$0] },
            peakDaySeconds: peakDaySeconds,
            activeDays: activeDays,
            todayColumnIndex: todayColumnIndex
        )
    }

    private func startOfWeek(for date: Date) -> Date {
        let dayStart = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: dayStart) // 1=Sun, 2=Mon, ... 7=Sat
        let daysSinceMonday = (weekday - 2 + 7) % 7
        return calendar.date(byAdding: .day, value: -daysSinceMonday, to: dayStart) ?? dayStart
    }

    private func formatDateRange(start: Date, end: Date) -> String {
        let sMonth = calendar.component(.month, from: start)
        let sDay = calendar.component(.day, from: start)
        let eMonth = calendar.component(.month, from: end)
        let eDay = calendar.component(.day, from: end)
        if sMonth == eMonth {
            return "\(sMonth)/\(sDay)–\(eDay)"
        }
        return "\(sMonth)/\(sDay)–\(eMonth)/\(eDay)"
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            sessions = []
            return
        }
        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            sessions = try decoder.decode([FocusSession].self, from: data)
        } catch {
            sessions = []
        }
    }

    private func save() {
        do {
            let directory = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.sortedKeys]
            let data = try encoder.encode(sessions)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            // Best-effort persistence
        }
    }
}
