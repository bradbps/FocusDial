import Foundation

enum TimerPhase: String, Equatable, Codable {
    case idle
    case running
    case paused
    case ringing

    var statusCode: String {
        switch self {
        case .idle: return "RDY"
        case .running: return "RUN"
        case .paused: return "PAU"
        case .ringing: return "END"
        }
    }
}

enum AppTab: String, CaseIterable, Identifiable {
    case focus
    case stats

    var id: String { rawValue }

    var title: String {
        switch self {
        case .focus: return "專注"
        case .stats: return "統計"
        }
    }
}

enum AppTheme: String, Codable, CaseIterable {
    case dark
    case light

    var label: String {
        switch self {
        case .dark: return "深色"
        case .light: return "淺色"
        }
    }

    var toggled: AppTheme {
        self == .dark ? .light : .dark
    }
}

enum BGMTrack: String, Codable, CaseIterable, Identifiable {
    case deepSpace
    case warmRain
    case lofiDrift
    case forestWind
    case binauralFocus

    var id: String { rawValue }

    var title: String {
        switch self {
        case .deepSpace: return "深沉音景"
        case .warmRain: return "細雨窗景"
        case .lofiDrift: return "柔和電鋼琴"
        case .forestWind: return "微風林間"
        case .binauralFocus: return "專注諧波"
        }
    }

    var subtitle: String {
        switch self {
        case .deepSpace: return "Deep Space"
        case .warmRain: return "Warm Rain"
        case .lofiDrift: return "Lo-Fi Drift"
        case .forestWind: return "Forest Wind"
        case .binauralFocus: return "Binaural Focus"
        }
    }
}

enum AlarmSound: String, Codable, CaseIterable, Identifiable {
    case zenBowl
    case softChime
    case crystalBell
    case warmMarimba
    case classicDigital

    var id: String { rawValue }

    var title: String {
        switch self {
        case .zenBowl: return "頌缽禪磬"
        case .softChime: return "柔和風鈴"
        case .crystalBell: return "水晶鐘聲"
        case .warmMarimba: return "溫潤木琴"
        case .classicDigital: return "經典數位"
        }
    }

    var subtitle: String {
        switch self {
        case .zenBowl: return "Zen Bowl"
        case .softChime: return "Soft Chime"
        case .crystalBell: return "Crystal Bell"
        case .warmMarimba: return "Warm Marimba"
        case .classicDigital: return "Classic Digital"
        }
    }
}

enum DayPeriod: String, CaseIterable {
    case am
    case pm
    case eve

    var title: String {
        switch self {
        case .am: return "上午"
        case .pm: return "下午"
        case .eve: return "晚間"
        }
    }

    var rowIndex: Int {
        switch self {
        case .am: return 0
        case .pm: return 1
        case .eve: return 2
        }
    }

    static func from(hour: Int) -> DayPeriod {
        switch hour {
        case 5..<12: return .am
        case 12..<18: return .pm
        default: return .eve
        }
    }
}

struct FocusSession: Codable, Identifiable, Equatable {
    let id: UUID
    let completedAt: Date
    let durationSeconds: Int

    init(id: UUID = UUID(), completedAt: Date = Date(), durationSeconds: Int) {
        self.id = id
        self.completedAt = completedAt
        self.durationSeconds = durationSeconds
    }
}

struct AppSettings: Codable, Equatable {
    static let minDurationSeconds = 5
    static let maxAllowedDurationSeconds = 35_999 // 9h 59m 59s

    var maxDurationSeconds: Int = 1500
    var masterVolume: Float = 0.85
    var bgmEnabled: Bool = true
    var selectedBGM: BGMTrack = .deepSpace
    var selectedAlarm: AlarmSound = .zenBowl
    var theme: AppTheme = .dark
    var showMenuBarTimer: Bool = false
    var completedCyclesInSet: Int = 0
}

enum TimeFormatting {
    static func clampDurationSeconds(_ total: Int) -> Int {
        min(max(total, AppSettings.minDurationSeconds), AppSettings.maxAllowedDurationSeconds)
    }

    static func computeCustomDurationSeconds(hours: Int, minutes: Int, seconds: Int) -> Int {
        let total = max(0, hours) * 3600 + max(0, minutes) * 60 + max(0, seconds)
        return clampDurationSeconds(total)
    }

    static func splitHMS(seconds: Int) -> (hours: Int, minutes: Int, seconds: Int) {
        let clamped = max(0, seconds)
        return (clamped / 3600, (clamped % 3600) / 60, clamped % 60)
    }

    static func formatClockString(seconds: Int) -> String {
        let safe = max(0, seconds)
        let h = safe / 3600
        let m = (safe % 3600) / 60
        let s = safe % 60
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%02d:%02d", m, s)
    }

    static func formatHumanDuration(seconds: Int) -> String {
        let safe = max(0, seconds)
        let h = safe / 3600
        let m = (safe % 3600) / 60
        let s = safe % 60
        var parts: [String] = []
        if h > 0 { parts.append("\(h) 小時") }
        if m > 0 { parts.append("\(m) 分鐘") }
        if s > 0 || parts.isEmpty { parts.append("\(s) 秒") }
        if h > 0 && s == 0 && m > 0 {
            return "\(h) 小時 \(m) 分"
        }
        if h == 0 && m > 0 && s > 0 {
            return "\(m) 分 \(s) 秒"
        }
        return parts.joined(separator: " ")
    }

    static func formatStatsDuration(seconds: Int) -> String {
        let safe = max(0, seconds)
        if safe == 0 {
            return "0m"
        }
        if safe < 60 {
            return "\(safe)s"
        }
        let totalMinutes = safe / 60
        let h = totalMinutes / 60
        let m = totalMinutes % 60
        if h > 0 {
            return m > 0 ? "\(h)h \(m)m" : "\(h)h"
        }
        return "\(m)m"
    }
}
