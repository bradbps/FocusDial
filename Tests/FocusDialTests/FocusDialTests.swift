import AVFoundation
import XCTest
@testable import FocusDial

final class FocusDialTests: XCTestCase {

    // MARK: - TimeFormatting & Custom Ceiling Clamping

    func testTimeFormatting() {
        XCTAssertEqual(TimeFormatting.formatClockString(seconds: 0), "00:00")
        XCTAssertEqual(TimeFormatting.formatClockString(seconds: 59), "00:59")
        XCTAssertEqual(TimeFormatting.formatClockString(seconds: 1500), "25:00")
        XCTAssertEqual(TimeFormatting.formatClockString(seconds: 3600), "1:00:00")
        XCTAssertEqual(TimeFormatting.formatClockString(seconds: 5405), "1:30:05")

        XCTAssertEqual(TimeFormatting.formatStatsDuration(seconds: 0), "0m")
        XCTAssertEqual(TimeFormatting.formatStatsDuration(seconds: 45), "45s")
        XCTAssertEqual(TimeFormatting.formatStatsDuration(seconds: 3000), "50m")
        XCTAssertEqual(TimeFormatting.formatStatsDuration(seconds: 33000), "9h 10m")

        XCTAssertEqual(TimeFormatting.computeCustomDurationSeconds(hours: 0, minutes: 0, seconds: 1), 5)
        XCTAssertEqual(TimeFormatting.computeCustomDurationSeconds(hours: 12, minutes: 0, seconds: 0), 35_999)
        XCTAssertEqual(TimeFormatting.computeCustomDurationSeconds(hours: 1, minutes: 15, seconds: 30), 4530)
    }

    // MARK: - Pure DSP Audio Synthesis Verification

    func testDialTickBuffersValid() {
        for isMajor in [false, true] {
            let buffer = AudioSynthesizer.makeDialTickBuffer(isMajor: isMajor)
            assertValidNonSilentStereoBuffer(buffer, name: "DialTick(\(isMajor))")
        }
    }

    func testAllBGMTracksValidAndSeamlessLoop() {
        for track in BGMTrack.allCases {
            let buffer = AudioSynthesizer.makeBGMBuffer(track: track)
            assertValidNonSilentStereoBuffer(buffer, name: "BGM(\(track.rawValue))")

            // Verify seamless overlap-add boundary has minimal discontinuity
            let len = Int(buffer.frameLength)
            if let ch0 = buffer.floatChannelData?[0] {
                let seamJump = abs(ch0[len - 1] - ch0[0])
                XCTAssertLessThan(seamJump, 0.05, "BGM \(track.rawValue) seam jump too large: \(seamJump)")
            }
        }
    }

    func testAllAlarmSoundsValid() {
        for sound in AlarmSound.allCases {
            let buffer = AudioSynthesizer.makeAlarmBuffer(sound: sound)
            assertValidNonSilentStereoBuffer(buffer, name: "Alarm(\(sound.rawValue))")
        }
    }

    // MARK: - StatsStore Aggregation & Persistence

    @MainActor
    func testStatsStoreWeeklyHeatmapAndPersistence() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("FocusDialTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let fileURL = tempDir.appendingPathComponent("sessions.json")

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        cal.firstWeekday = 2

        // Fixed reference date: Wednesday 2026-12-09 14:00 UTC
        let wedAfternoon = cal.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 14, minute: 0))!
        let monMorning = cal.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 9, minute: 30))!
        let thuEvening = cal.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 20, minute: 15))!
        let thuAfternoon = cal.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 15, minute: 0))!
        let prevTueMorning = cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 10, minute: 0))!

        let store = StatsStore(fileURL: fileURL, calendar: cal)
        store.recordSession(durationSeconds: 1500, at: monMorning)
        store.recordSession(durationSeconds: 1800, at: wedAfternoon)
        store.recordSession(durationSeconds: 2400, at: thuAfternoon)
        store.recordSession(durationSeconds: 3000, at: thuEvening)
        store.recordSession(durationSeconds: 1200, at: prevTueMorning)

        let thisWeek = store.weekSummary(weekOffset: 0, referenceDate: wedAfternoon)
        XCTAssertEqual(thisWeek.sessionCount, 4)
        XCTAssertEqual(thisWeek.totalSeconds, 8700)
        XCTAssertEqual(thisWeek.activeDays, 3)
        XCTAssertEqual(thisWeek.peakDayIndex, 3) // Thursday
        XCTAssertEqual(thisWeek.peakDayLabel, "週四")
        XCTAssertEqual(thisWeek.peakDaySeconds, 5400)
        XCTAssertEqual(thisWeek.todayColumnIndex, 2) // Wednesday
        XCTAssertEqual(thisWeek.grid[0][0], 1500) // Mon AM
        XCTAssertEqual(thisWeek.grid[1][2], 1800) // Wed PM
        XCTAssertEqual(thisWeek.grid[1][3], 2400) // Thu PM
        XCTAssertEqual(thisWeek.grid[2][3], 3000) // Thu EVE

        let lastWeek = store.weekSummary(weekOffset: -1, referenceDate: wedAfternoon)
        XCTAssertEqual(lastWeek.sessionCount, 1)
        XCTAssertEqual(lastWeek.totalSeconds, 1200)
        XCTAssertEqual(lastWeek.grid[0][1], 1200) // Prev Tue AM
        XCTAssertNil(lastWeek.todayColumnIndex)

        // Verify JSON reload persistence
        let reloaded = StatsStore(fileURL: fileURL, calendar: cal)
        XCTAssertEqual(reloaded.sessions.count, 5)
        XCTAssertEqual(reloaded.weekSummary(weekOffset: 0, referenceDate: wedAfternoon).totalSeconds, 8700)
    }

    // MARK: - TimerViewModel Transitions & Custom Dial Ceiling

    @MainActor
    func testViewModelCustomCeilingAndDialClamp() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("FocusDialVM-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let suiteName = "FocusDialTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = StatsStore(fileURL: tempDir.appendingPathComponent("sessions.json"))
        let vm = TimerViewModel(statsStore: store, userDefaults: defaults)

        XCTAssertEqual(vm.phase, .idle)
        XCTAssertEqual(vm.settings.maxDurationSeconds, 1500)

        // Apply custom ceiling of 45m 00s
        vm.applyCustomMaxDuration(hours: 0, minutes: 45, seconds: 0)
        XCTAssertEqual(vm.settings.maxDurationSeconds, 2700)
        XCTAssertEqual(vm.remainingSeconds, 2700, accuracy: 0.001)

        // Drag beyond upper limit should clamp to 2700, drag below min clamps to 6
        vm.beginDialDrag()
        XCTAssertEqual(vm.statusCode, "SET")
        vm.updateDialSeconds(9999)
        XCTAssertEqual(vm.remainingSeconds, 2700, accuracy: 0.001)
        vm.updateDialSeconds(0)
        XCTAssertEqual(vm.remainingSeconds, 6, accuracy: 0.001)
        vm.updateDialSeconds(900)
        vm.endDialDrag()
        XCTAssertEqual(vm.remainingSeconds, 900, accuracy: 0.001)
        XCTAssertEqual(vm.phase, .idle)

        // Start -> Pause -> Reset -> Stop transitions
        vm.startFocus()
        XCTAssertEqual(vm.phase, .running)
        vm.pauseFocus()
        XCTAssertEqual(vm.phase, .paused)
        vm.resetFocus()
        XCTAssertEqual(vm.remainingSeconds, 2700, accuracy: 0.001)
        vm.stopFocus()
        XCTAssertEqual(vm.phase, .idle)
        XCTAssertEqual(vm.remainingSeconds, 2700, accuracy: 0.001)
    }

    // MARK: - Helpers

    private func assertValidNonSilentStereoBuffer(
        _ buffer: AVAudioPCMBuffer,
        name: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertEqual(buffer.format.channelCount, 2, "\(name) must be stereo", file: file, line: line)
        XCTAssertGreaterThan(buffer.frameLength, 0, "\(name) must not be empty", file: file, line: line)

        guard let left = buffer.floatChannelData?[0],
              let right = buffer.floatChannelData?[1] else {
            XCTFail("\(name) missing floatChannelData", file: file, line: line)
            return
        }

        var sumSq: Double = 0
        var peak: Float = 0
        let count = Int(buffer.frameLength)
        for i in 0..<count {
            let l = left[i]
            let r = right[i]
            XCTAssertTrue(l.isFinite && r.isFinite, "\(name) contains non-finite sample", file: file, line: line)
            peak = max(peak, abs(l), abs(r))
            sumSq += Double(l * l + r * r)
        }

        let rms = sqrt(sumSq / Double(count * 2))
        XCTAssertGreaterThan(rms, 0.001, "\(name) appears silent (rms=\(rms))", file: file, line: line)
        XCTAssertLessThanOrEqual(peak, 1.0, "\(name) clipped above 1.0 (peak=\(peak))", file: file, line: line)
    }
}
