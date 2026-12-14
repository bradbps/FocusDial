import Combine
import Foundation
import UserNotifications

@MainActor
final class TimerViewModel: ObservableObject {
    @Published private(set) var phase: TimerPhase = .idle {
        didSet { onStatusDidChange?() }
    }
    @Published var activeTab: AppTab = .focus
    @Published var settings: AppSettings {
        didSet {
            persistSettings()
            audioEngine.masterVolume = settings.masterVolume
            if oldValue.bgmEnabled != settings.bgmEnabled {
                handleBGMSettingChanged()
            } else if oldValue.selectedBGM != settings.selectedBGM && phase == .running && settings.bgmEnabled {
                audioEngine.switchBGMTrack(settings.selectedBGM)
            }
            if oldValue.showMenuBarTimer != settings.showMenuBarTimer || oldValue.maxDurationSeconds != settings.maxDurationSeconds {
                onStatusDidChange?()
            }
        }
    }
    @Published var remainingSeconds: Double {
        didSet {
            let newCeil = Int(ceil(remainingSeconds))
            if newCeil != lastNotifiedSecond {
                lastNotifiedSecond = newCeil
                onStatusDidChange?()
            }
        }
    }
    @Published private(set) var isDraggingDial: Bool = false
    @Published var showSettings: Bool = false
    @Published var showTimeEditor: Bool = false

    let statsStore: StatsStore
    let audioEngine: AudioEngine

    var onTimerCompleted: (() -> Void)?
    var onRequestMinimizeToMenuBar: (() -> Void)?
    var onStatusDidChange: (() -> Void)?

    private let userDefaults: UserDefaults
    private let settingsKey = "FocusDial.AppSettings.v1"

    private var countdownTimer: Timer?
    private var targetEndDate: Date?
    private var lastCountdownTickDate: Date?
    private var accumulatedFocusedSeconds: Double = 0
    private var lastTickIndex: Int?
    private var lastNotifiedSecond: Int = -1

    init(
        statsStore: StatsStore,
        audioEngine: AudioEngine? = nil,
        userDefaults: UserDefaults = .standard
    ) {
        self.statsStore = statsStore
        self.userDefaults = userDefaults

        let loadedSettings: AppSettings
        if let data = userDefaults.data(forKey: settingsKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            var s = decoded
            s.maxDurationSeconds = TimeFormatting.clampDurationSeconds(s.maxDurationSeconds)
            s.masterVolume = min(max(s.masterVolume, 0.0), 1.0)
            s.completedCyclesInSet = ((s.completedCyclesInSet % 4) + 4) % 4
            loadedSettings = s
        } else {
            loadedSettings = AppSettings()
        }

        self.settings = loadedSettings
        self.audioEngine = audioEngine ?? AudioEngine(initialVolume: loadedSettings.masterVolume)
        self.remainingSeconds = Double(loadedSettings.maxDurationSeconds)
        self.lastNotifiedSecond = loadedSettings.maxDurationSeconds
    }

    // MARK: - Computed Display Helpers

    var statusCode: String {
        if isDraggingDial {
            return "SET"
        }
        return phase.statusCode
    }

    var cycleText: String {
        String(format: "%02d/04", settings.completedCyclesInSet + 1)
    }

    var dialTickStep: Double {
        settings.maxDurationSeconds < 60 ? 1.0 : 6.0
    }

    var dialMinSeconds: Double {
        settings.maxDurationSeconds < 60 ? 1.0 : 6.0
    }

    var statusCaption: String {
        if isDraggingDial {
            let secs = Int(round(remainingSeconds))
            return "調整時間 · \(TimeFormatting.formatHumanDuration(seconds: secs))"
        }
        switch phase {
        case .idle:
            return "準備就緒 · \(TimeFormatting.formatHumanDuration(seconds: settings.maxDurationSeconds))"
        case .running:
            return "專注進行中 · \(TimeFormatting.formatHumanDuration(seconds: settings.maxDurationSeconds))"
        case .paused:
            return "已暫停 · 剩餘 \(TimeFormatting.formatClockString(seconds: Int(ceil(remainingSeconds))))"
        case .ringing:
            return "專注時間完成 · 點擊停止提醒"
        }
    }

    // MARK: - Timer Controls

    func startFocus() {
        showSettings = false
        showTimeEditor = false

        if remainingSeconds < 1.0 {
            remainingSeconds = Double(settings.maxDurationSeconds)
        }
        accumulatedFocusedSeconds = 0
        phase = .running
        startCountdownLoop()

        if settings.bgmEnabled {
            audioEngine.startBGM(track: settings.selectedBGM)
        }
    }

    func pauseFocus() {
        guard phase == .running else { return }
        syncRemainingFromClock()
        stopCountdownLoop()
        phase = .paused
        audioEngine.stopBGM(fadeOut: true)
    }

    func resumeFocus() {
        guard phase == .paused else { return }
        if remainingSeconds < 1.0 {
            remainingSeconds = Double(settings.maxDurationSeconds)
        }
        phase = .running
        startCountdownLoop()
        if settings.bgmEnabled {
            audioEngine.startBGM(track: settings.selectedBGM)
        }
    }

    func resetFocus() {
        let maxSecs = Double(settings.maxDurationSeconds)
        remainingSeconds = maxSecs
        accumulatedFocusedSeconds = 0

        if phase == .running {
            targetEndDate = Date().addingTimeInterval(maxSecs)
            lastCountdownTickDate = Date()
        } else if phase == .ringing {
            audioEngine.stopAlarm()
            phase = .idle
        }
        onStatusDidChange?()
    }

    func stopFocus() {
        stopCountdownLoop()
        audioEngine.stopBGM(fadeOut: true)
        audioEngine.stopAlarm()
        accumulatedFocusedSeconds = 0
        phase = .idle
        remainingSeconds = Double(settings.maxDurationSeconds)
    }

    func dismissAlarm() {
        guard phase == .ringing else { return }
        audioEngine.stopAlarm()
        accumulatedFocusedSeconds = 0
        phase = .idle
        remainingSeconds = Double(settings.maxDurationSeconds)
    }

    func togglePlayPause() {
        switch phase {
        case .idle:
            startFocus()
        case .running:
            pauseFocus()
        case .paused:
            resumeFocus()
        case .ringing:
            dismissAlarm()
        }
    }

    // MARK: - Custom Upper-Limit Time Input

    func applyCustomMaxDuration(hours: Int, minutes: Int, seconds: Int) {
        let clamped = TimeFormatting.computeCustomDurationSeconds(hours: hours, minutes: minutes, seconds: seconds)
        settings.maxDurationSeconds = clamped

        if phase == .ringing {
            audioEngine.stopAlarm()
            phase = .idle
        }

        remainingSeconds = Double(clamped)
        accumulatedFocusedSeconds = 0

        if phase == .running {
            targetEndDate = Date().addingTimeInterval(remainingSeconds)
            lastCountdownTickDate = Date()
        }

        showTimeEditor = false
        onStatusDidChange?()
    }

    // MARK: - Interactive Dial Drag & Scroll

    func beginDialDrag() {
        guard phase != .ringing else { return }
        isDraggingDial = true
        lastTickIndex = Int(floor(remainingSeconds / dialTickStep + 1e-6))

        if phase == .running {
            syncRemainingFromClock()
            stopCountdownLoop()
        }
    }

    func updateDialSeconds(_ rawSeconds: Double) {
        guard isDraggingDial else { return }
        let step = dialTickStep
        let clamped = min(max(rawSeconds, dialMinSeconds), Double(settings.maxDurationSeconds))
        let tickIndex = Int(floor(clamped / step + 1e-6))

        if let prev = lastTickIndex, tickIndex != prev {
            let majorMod = settings.maxDurationSeconds < 60 ? 5 : 10
            let isMajor = (tickIndex % majorMod) == 0
            audioEngine.playDialTick(isMajor: isMajor)
            lastTickIndex = tickIndex
        } else if lastTickIndex == nil {
            lastTickIndex = tickIndex
        }

        remainingSeconds = clamped
    }

    func endDialDrag() {
        guard isDraggingDial else { return }
        let step = dialTickStep
        let maxSecs = Double(settings.maxDurationSeconds)

        if maxSecs - remainingSeconds < step * 0.45 {
            remainingSeconds = maxSecs
        } else {
            let snapped = (remainingSeconds / step).rounded() * step
            remainingSeconds = min(max(snapped, dialMinSeconds), maxSecs)
        }

        isDraggingDial = false
        lastTickIndex = nil

        if phase == .running {
            startCountdownLoop()
        }
        onStatusDidChange?()
    }

    func nudgeDialByScroll(deltaSeconds: Double) {
        guard phase != .ringing, !isDraggingDial else { return }
        let step = dialTickStep
        let maxSecs = Double(settings.maxDurationSeconds)

        let currentTick = Int(floor(remainingSeconds / step + 1e-6))
        let next = min(max(remainingSeconds + deltaSeconds, dialMinSeconds), maxSecs)
        let nextTick = Int(floor(next / step + 1e-6))

        if nextTick != currentTick {
            let majorMod = settings.maxDurationSeconds < 60 ? 5 : 10
            audioEngine.playDialTick(isMajor: (nextTick % majorMod) == 0)
        }

        remainingSeconds = next
        if phase == .running {
            targetEndDate = Date().addingTimeInterval(remainingSeconds)
            lastCountdownTickDate = Date()
        }
    }

    // MARK: - Audio Preview & Settings Actions

    func previewAlarm(_ sound: AlarmSound) {
        audioEngine.previewAlarm(sound: sound)
    }

    func previewBGM(_ track: BGMTrack) {
        let shouldResume = (phase == .running && settings.bgmEnabled)
        audioEngine.previewBGM(track: track, resumeMainBGM: shouldResume, mainTrack: settings.selectedBGM)
    }

    func requestMinimizeToMenuBar() {
        showSettings = false
        showTimeEditor = false
        onRequestMinimizeToMenuBar?()
    }

    // MARK: - Internal Countdown Engine

    private func startCountdownLoop() {
        stopCountdownLoop()
        let now = Date()
        targetEndDate = now.addingTimeInterval(remainingSeconds)
        lastCountdownTickDate = now

        let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleCountdownTick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        countdownTimer = timer
    }

    private func stopCountdownLoop() {
        countdownTimer?.invalidate()
        countdownTimer = nil
        targetEndDate = nil
        lastCountdownTickDate = nil
    }

    private func syncRemainingFromClock() {
        let now = Date()
        if let last = lastCountdownTickDate {
            accumulatedFocusedSeconds += max(0, now.timeIntervalSince(last))
            lastCountdownTickDate = now
        }
        if let end = targetEndDate {
            remainingSeconds = max(0, end.timeIntervalSince(now))
        }
    }

    private func handleCountdownTick() {
        guard phase == .running, !isDraggingDial else { return }
        syncRemainingFromClock()

        if remainingSeconds <= 0.01 {
            completeCountdown()
        }
    }

    private func completeCountdown() {
        stopCountdownLoop()
        remainingSeconds = 0
        phase = .ringing

        let recordedSeconds = max(1, Int(round(accumulatedFocusedSeconds > 0.5 ? accumulatedFocusedSeconds : Double(settings.maxDurationSeconds))))
        accumulatedFocusedSeconds = 0

        statsStore.recordSession(durationSeconds: recordedSeconds)
        settings.completedCyclesInSet = (settings.completedCyclesInSet + 1) % 4

        audioEngine.stopBGM(fadeOut: true)
        audioEngine.startRepeatingAlarm(sound: settings.selectedAlarm)

        sendCompletionNotification(durationSeconds: recordedSeconds)
        onTimerCompleted?()
    }

    private func handleBGMSettingChanged() {
        guard phase == .running else { return }
        if settings.bgmEnabled {
            audioEngine.startBGM(track: settings.selectedBGM)
        } else {
            audioEngine.stopBGM(fadeOut: true)
        }
    }

    private func persistSettings() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        userDefaults.set(data, forKey: settingsKey)
    }

    private func sendCompletionNotification(durationSeconds: Int) {
        guard Bundle.main.bundleURL.pathExtension == "app",
              Bundle.main.bundleIdentifier != nil else {
            return
        }
        let content = UNMutableNotificationContent()
        content.title = "專注計時完成"
        content.body = "已完成 \(TimeFormatting.formatHumanDuration(seconds: durationSeconds)) 的專注時段。"
        content.sound = nil // Handled by our custom AlarmSound engine

        let request = UNNotificationRequest(
            identifier: "FocusDial.Complete.\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}
