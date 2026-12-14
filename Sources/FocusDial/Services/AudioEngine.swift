import AVFoundation
import Foundation

// MARK: - Deterministic PRNG for procedural rain & wind textures

private struct SplitMix64RNG {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed
    }

    mutating func nextUInt64() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }

    /// Returns uniform sample in [-1.0, 1.0]
    mutating func nextSignedFloat() -> Double {
        let u = Double(nextUInt64() >> 11) / Double(1 << 53)
        return u * 2.0 - 1.0
    }

    mutating func nextUnit() -> Double {
        Double(nextUInt64() >> 11) / Double(1 << 53)
    }
}

// MARK: - Pure DSP Synthesizer (Testable without audio hardware)

enum AudioSynthesizer {
    static let sampleRate: Double = 44_100.0
    static let bgmLoopDurationSeconds: Double = 12.0

    static var stereoFormat: AVAudioFormat {
        AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
    }

    static func makeDialTickBuffer(isMajor: Bool) -> AVAudioPCMBuffer {
        let duration: Double = isMajor ? 0.024 : 0.018
        let frameCount = AVAudioFrameCount(duration * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: stereoFormat, frameCapacity: frameCount)!
        buffer.frameLength = frameCount

        guard let left = buffer.floatChannelData?[0],
              let right = buffer.floatChannelData?[1] else {
            return buffer
        }

        let hiFreq = isMajor ? 1850.0 : 2650.0
        let bodyFreq = isMajor ? 620.0 : 940.0
        let gain = isMajor ? 0.52 : 0.36

        var rng = SplitMix64RNG(seed: isMajor ? 0xA101 : 0xB202)

        for i in 0..<Int(frameCount) {
            let t = Double(i) / sampleRate
            let attack = min(1.0, t / 0.0007)
            let envHi = attack * exp(-t / (isMajor ? 0.0042 : 0.0031))
            let envBody = attack * exp(-t / (isMajor ? 0.0078 : 0.0052))
            let envClick = exp(-t / 0.0012)

            let clickNoise = rng.nextSignedFloat() * 0.25 * envClick
            let hiTone = sin(2.0 * .pi * hiFreq * t) * 0.55 * envHi
            let bodyTone = sin(2.0 * .pi * bodyFreq * t) * 0.45 * envBody
            let sample = Float(tanh((clickNoise + hiTone + bodyTone) * gain * 1.4))

            left[i] = sample
            right[i] = sample
        }

        return buffer
    }

    static func makeBGMBuffer(track: BGMTrack) -> AVAudioPCMBuffer {
        let loopFrames = Int(bgmLoopDurationSeconds * sampleRate)
        let crossfadeFrames = Int(1.5 * sampleRate)
        let rawFrames = loopFrames + crossfadeFrames

        var rawL = [Double](repeating: 0.0, count: rawFrames)
        var rawR = [Double](repeating: 0.0, count: rawFrames)

        switch track {
        case .deepSpace:
            renderDeepSpace(intoL: &rawL, intoR: &rawR, frameCount: rawFrames)
        case .warmRain:
            renderWarmRain(intoL: &rawL, intoR: &rawR, frameCount: rawFrames)
        case .lofiDrift:
            renderLofiDrift(intoL: &rawL, intoR: &rawR, frameCount: rawFrames)
        case .forestWind:
            renderForestWind(intoL: &rawL, intoR: &rawR, frameCount: rawFrames)
        case .binauralFocus:
            renderBinauralFocus(intoL: &rawL, intoR: &rawR, frameCount: rawFrames)
        }

        // Equal-power overlap-add for seamless click-free looping
        let buffer = AVAudioPCMBuffer(pcmFormat: stereoFormat, frameCapacity: AVAudioFrameCount(loopFrames))!
        buffer.frameLength = AVAudioFrameCount(loopFrames)
        guard let outL = buffer.floatChannelData?[0],
              let outR = buffer.floatChannelData?[1] else {
            return buffer
        }

        for i in 0..<loopFrames {
            let lVal: Double
            let rVal: Double
            if i < crossfadeFrames {
                let u = Double(i) / Double(crossfadeFrames)
                let fadeIn = sin(u * .pi * 0.5)
                let fadeOut = cos(u * .pi * 0.5)
                lVal = rawL[i] * fadeIn + rawL[loopFrames + i] * fadeOut
                rVal = rawR[i] * fadeIn + rawR[loopFrames + i] * fadeOut
            } else {
                lVal = rawL[i]
                rVal = rawR[i]
            }
            outL[i] = Float(tanh(lVal))
            outR[i] = Float(tanh(rVal))
        }

        return buffer
    }

    static func makeAlarmBuffer(sound: AlarmSound) -> AVAudioPCMBuffer {
        let duration: Double
        switch sound {
        case .zenBowl: duration = 3.2
        case .softChime: duration = 3.0
        case .crystalBell: duration = 2.8
        case .warmMarimba: duration = 2.6
        case .classicDigital: duration = 2.6
        }

        let frameCount = Int(duration * sampleRate)
        let buffer = AVAudioPCMBuffer(pcmFormat: stereoFormat, frameCapacity: AVAudioFrameCount(frameCount))!
        buffer.frameLength = AVAudioFrameCount(frameCount)

        guard let outL = buffer.floatChannelData?[0],
              let outR = buffer.floatChannelData?[1] else {
            return buffer
        }

        var lBuf = [Double](repeating: 0.0, count: frameCount)
        var rBuf = [Double](repeating: 0.0, count: frameCount)

        switch sound {
        case .zenBowl:
            renderZenBowlAlarm(intoL: &lBuf, intoR: &rBuf, frameCount: frameCount)
        case .softChime:
            renderSoftChimeAlarm(intoL: &lBuf, intoR: &rBuf, frameCount: frameCount)
        case .crystalBell:
            renderCrystalBellAlarm(intoL: &lBuf, intoR: &rBuf, frameCount: frameCount)
        case .warmMarimba:
            renderWarmMarimbaAlarm(intoL: &lBuf, intoR: &rBuf, frameCount: frameCount)
        case .classicDigital:
            renderClassicDigitalAlarm(intoL: &lBuf, intoR: &rBuf, frameCount: frameCount)
        }

        // Normalize gently to ~ -3.5 dBFS peak with smooth tail fadeout
        var peak = 0.0001
        for i in 0..<frameCount {
            peak = max(peak, abs(lBuf[i]), abs(rBuf[i]))
        }
        let scale = 0.65 / peak
        let tailFadeSamples = Int(0.06 * sampleRate)

        for i in 0..<frameCount {
            var env = 1.0
            if i >= frameCount - tailFadeSamples {
                env = Double(frameCount - i) / Double(tailFadeSamples)
            }
            outL[i] = Float(tanh(lBuf[i] * scale * env))
            outR[i] = Float(tanh(rBuf[i] * scale * env))
        }

        return buffer
    }

    // MARK: - BGM Synthesis

    private static func renderDeepSpace(intoL: inout [Double], intoR: inout [Double], frameCount: Int) {
        // Warm D Dorian layered ambient pad inspired by Timer.mp4
        let voices: [(freq: Double, weight: Double, detune: Double)] = [
            (73.42, 0.34, 0.18),   // D2
            (110.00, 0.25, -0.22), // A2
            (146.83, 0.24, 0.28),  // D3
            (164.81, 0.15, -0.32), // E3
            (174.61, 0.14, 0.35),  // F3
            (220.00, 0.14, -0.26)  // A3
        ]

        var lpL = 0.0
        var lpR = 0.0

        for i in 0..<frameCount {
            let t = Double(i) / sampleRate
            let breath = 0.5 + 0.5 * sin(2.0 * .pi * t / 6.0)
            let shimmer = 0.5 + 0.5 * sin(2.0 * .pi * t / 4.0 + 1.1)

            var sumL = 0.0
            var sumR = 0.0

            for (idx, v) in voices.enumerated() {
                let fL = v.freq + v.detune
                let fR = v.freq - v.detune
                let phaseShift = Double(idx) * 0.7

                let sL = sin(2.0 * .pi * fL * t + phaseShift)
                    + (0.28 * breath) * sin(4.0 * .pi * fL * t)
                    + (0.10 * shimmer) * sin(6.0 * .pi * fL * t)
                let sR = sin(2.0 * .pi * fR * t + phaseShift + 0.4)
                    + (0.28 * breath) * sin(4.0 * .pi * fR * t + 0.3)
                    + (0.10 * shimmer) * sin(6.0 * .pi * fR * t + 0.5)

                sumL += sL * v.weight
                sumR += sR * v.weight
            }

            let cutoff = 0.06 + 0.05 * breath
            lpL += cutoff * (sumL - lpL)
            lpR += cutoff * (sumR - lpR)

            intoL[i] = lpL * 0.32
            intoR[i] = lpR * 0.32
        }
    }

    private static func renderWarmRain(intoL: inout [Double], intoR: inout [Double], frameCount: Int) {
        var rng = SplitMix64RNG(seed: 0x5241494E)
        var brownL = 0.0
        var brownR = 0.0
        var lpL = 0.0
        var lpR = 0.0

        // Schedule gentle raindrop pings across the buffer
        struct Droplet {
            let startFrame: Int
            let freq: Double
            let pan: Double
            let amp: Double
        }
        var droplets: [Droplet] = []
        var cursor = 4000
        while cursor < frameCount - 4000 {
            let gap = 5500 + Int(rng.nextUnit() * 14000.0)
            let freq = 1100.0 + rng.nextUnit() * 1400.0
            let pan = rng.nextUnit()
            let amp = 0.018 + rng.nextUnit() * 0.025
            droplets.append(Droplet(startFrame: cursor, freq: freq, pan: pan, amp: amp))
            cursor += gap
        }

        for i in 0..<frameCount {
            let wL = rng.nextSignedFloat()
            let wR = rng.nextSignedFloat()

            // Warm brown+pink rain wash
            brownL = brownL * 0.965 + wL * 0.035
            brownR = brownR * 0.965 + wR * 0.035

            let rainL = brownL * 1.8 + wL * 0.065
            let rainR = brownR * 1.8 + wR * 0.065

            lpL += 0.14 * (rainL - lpL)
            lpR += 0.14 * (rainR - lpR)

            intoL[i] = lpL * 0.42
            intoR[i] = lpR * 0.42
        }

        let dropLen = Int(0.06 * sampleRate)
        for drop in droplets {
            let gainL = cos(drop.pan * .pi * 0.5) * drop.amp
            let gainR = sin(drop.pan * .pi * 0.5) * drop.amp
            for j in 0..<dropLen {
                let idx = drop.startFrame + j
                guard idx < frameCount else { break }
                let t = Double(j) / sampleRate
                let env = min(1.0, t / 0.002) * exp(-t / 0.011)
                let val = sin(2.0 * .pi * drop.freq * t) * env
                intoL[idx] += val * gainL
                intoR[idx] += val * gainR
            }
        }
    }

    private static func renderLofiDrift(intoL: inout [Double], intoR: inout [Double], frameCount: Int) {
        // Warm electric piano progression: Fmaj7 -> Em7 -> Dm9 -> Cmaj9 (3s per chord = 12s)
        let chords: [[Double]] = [
            [174.61, 220.00, 261.63, 329.63], // Fmaj7
            [164.81, 196.00, 246.94, 293.66], // Em7
            [146.83, 220.00, 261.63, 329.63], // Dm9
            [130.81, 196.00, 246.94, 293.66]  // Cmaj9
        ]

        let chordDuration = 3.0
        let chordFrames = Int(chordDuration * sampleRate)
        var rng = SplitMix64RNG(seed: 0x4C4F4649)

        for i in 0..<frameCount {
            let chordIdx = (i / chordFrames) % chords.count
            let localFrame = i % chordFrames
            let localT = Double(localFrame) / sampleRate
            let globalT = Double(i) / sampleRate

            let notes = chords[chordIdx]
            var sumL = 0.0
            var sumR = 0.0

            for (nIdx, freq) in notes.enumerated() {
                let stagger = Double(nIdx) * 0.045
                let noteT = localT - stagger
                guard noteT >= 0 else { continue }

                let attack = min(1.0, noteT / 0.018)
                let decay = exp(-noteT / 1.85)
                let release = localT > (chordDuration - 0.35)
                    ? max(0.0, (chordDuration - localT) / 0.35)
                    : 1.0
                let env = attack * decay * release

                // Gentle FM Rhodes tine
                let modIndex = 0.85 * exp(-noteT / 0.16)
                let phase = 2.0 * .pi * freq * noteT
                let tone = sin(phase + modIndex * sin(2.0 * phase)) + 0.15 * sin(2.0 * phase)

                let pan = 0.25 + 0.5 * (Double(nIdx) / Double(max(1, notes.count - 1)))
                sumL += tone * env * cos(pan * .pi * 0.5)
                sumR += tone * env * sin(pan * .pi * 0.5)
            }

            // Gentle stereo tremolo + subtle tape warmth
            let tremL = 0.88 + 0.12 * sin(2.0 * .pi * 1.5 * globalT)
            let tremR = 0.88 + 0.12 * sin(2.0 * .pi * 1.5 * globalT + 0.9)
            let hiss = rng.nextSignedFloat() * 0.0025

            intoL[i] = sumL * 0.12 * tremL + hiss
            intoR[i] = sumR * 0.12 * tremR + hiss
        }
    }

    private static func renderForestWind(intoL: inout [Double], intoR: inout [Double], frameCount: Int) {
        var rng = SplitMix64RNG(seed: 0x57494E44)
        var bpL = 0.0
        var lpL = 0.0
        var bpR = 0.0
        var lpR = 0.0

        let airNotes = [261.63, 392.00, 587.33] // C4, G4, D5 soft harmonic bed

        for i in 0..<frameCount {
            let t = Double(i) / sampleRate
            let breezeL = 0.5 + 0.5 * sin(2.0 * .pi * t / 4.5)
            let breezeR = 0.5 + 0.5 * sin(2.0 * .pi * t / 4.5 + 1.2)

            let nL = rng.nextSignedFloat()
            let nR = rng.nextSignedFloat()

            // Sweeping state-variable-style filtered wind
            let fL = 0.02 + 0.035 * breezeL
            let fR = 0.02 + 0.035 * breezeR
            lpL += fL * (nL - lpL)
            bpL += fL * (lpL - bpL)
            lpR += fR * (nR - lpR)
            bpR += fR * (lpR - bpR)

            var pad = 0.0
            for (idx, freq) in airNotes.enumerated() {
                let swell = 0.5 + 0.5 * sin(2.0 * .pi * t / 6.0 + Double(idx) * 2.1)
                pad += sin(2.0 * .pi * freq * t) * 0.015 * swell
            }

            intoL[i] = (bpL * (0.35 + 0.45 * breezeL)) * 0.45 + pad
            intoR[i] = (bpR * (0.35 + 0.45 * breezeR)) * 0.45 + pad
        }
    }

    private static func renderBinauralFocus(intoL: inout [Double], intoR: inout [Double], frameCount: Int) {
        // 136.1 Hz velvet drone with 6 Hz gentle stereo binaural warmth
        let baseFreq = 136.1
        let beatHz = 6.0
        let fifthFreq = baseFreq * 1.5
        let octFreq = baseFreq * 2.0

        for i in 0..<frameCount {
            let t = Double(i) / sampleRate
            let swell = 0.78 + 0.22 * sin(2.0 * .pi * t / 6.0)

            let lCore = sin(2.0 * .pi * baseFreq * t) * 0.48
                + sin(2.0 * .pi * fifthFreq * t) * 0.22
                + sin(2.0 * .pi * octFreq * t) * 0.14
            let rCore = sin(2.0 * .pi * (baseFreq + beatHz) * t) * 0.48
                + sin(2.0 * .pi * (fifthFreq + beatHz * 0.5) * t) * 0.22
                + sin(2.0 * .pi * octFreq * t + 0.4) * 0.14

            intoL[i] = lCore * 0.22 * swell
            intoR[i] = rCore * 0.22 * swell
        }
    }

    // MARK: - Alarm Synthesis

    private static func renderZenBowlAlarm(intoL: inout [Double], intoR: inout [Double], frameCount: Int) {
        let base = 396.0
        for i in 0..<frameCount {
            let t = Double(i) / sampleRate
            let attack = min(1.0, t / 0.018)
            let p1 = sin(2.0 * .pi * base * t) * exp(-t / 1.45)
            let p2 = sin(2.0 * .pi * (base * 2.756) * t) * 0.34 * exp(-t / 0.75)
            let p3 = sin(2.0 * .pi * (base * 5.404) * t) * 0.12 * exp(-t / 0.35)
            let shimmer = 0.85 + 0.15 * sin(2.0 * .pi * 1.8 * t)
            let shimmerR = 0.85 + 0.15 * sin(2.0 * .pi * 1.8 * t + 0.8)

            let core = (p1 + p2 + p3) * attack
            intoL[i] = core * shimmer
            intoR[i] = core * shimmerR
        }
    }

    private static func renderSoftChimeAlarm(intoL: inout [Double], intoR: inout [Double], frameCount: Int) {
        let notes: [(time: Double, freq: Double, pan: Double)] = [
            (0.00, 523.25, 0.30), // C5
            (0.18, 659.25, 0.42), // E5
            (0.36, 783.99, 0.55), // G5
            (0.54, 987.77, 0.65), // B5
            (0.72, 1174.66, 0.50) // D6
        ]

        for n in notes {
            let start = Int(n.time * sampleRate)
            let gainL = cos(n.pan * .pi * 0.5)
            let gainR = sin(n.pan * .pi * 0.5)
            for i in start..<frameCount {
                let t = Double(i - start) / sampleRate
                let attack = min(1.0, t / 0.006)
                let env = attack * exp(-t / 0.85)
                let val = (sin(2.0 * .pi * n.freq * t) + 0.25 * sin(4.0 * .pi * n.freq * t) * exp(-t / 0.35)) * env
                intoL[i] += val * gainL * 0.45
                intoR[i] += val * gainR * 0.45
            }
        }
    }

    private static func renderCrystalBellAlarm(intoL: inout [Double], intoR: inout [Double], frameCount: Int) {
        let hits: [(time: Double, freq: Double)] = [
            (0.00, 880.0),   // A5
            (0.45, 1318.51), // E6
            (0.90, 880.0)    // A5
        ]

        for hit in hits {
            let start = Int(hit.time * sampleRate)
            for i in start..<frameCount {
                let t = Double(i - start) / sampleRate
                let attack = min(1.0, t / 0.003)
                let p1 = sin(2.0 * .pi * hit.freq * t) * exp(-t / 0.72)
                let p2 = sin(2.0 * .pi * (hit.freq * 2.0) * t) * 0.32 * exp(-t / 0.40)
                let p3 = sin(2.0 * .pi * (hit.freq * 2.41) * t) * 0.16 * exp(-t / 0.22)
                let val = (p1 + p2 + p3) * attack * 0.42
                intoL[i] += val
                intoR[i] += val
            }
        }
    }

    private static func renderWarmMarimbaAlarm(intoL: inout [Double], intoR: inout [Double], frameCount: Int) {
        let notes: [(time: Double, freq: Double)] = [
            (0.00, 392.00), // G4
            (0.14, 493.88), // B4
            (0.28, 587.33), // D5
            (0.44, 783.99), // G5
            (1.15, 392.00), // G4
            (1.29, 587.33), // D5
            (1.43, 783.99)  // G5
        ]

        for (idx, n) in notes.enumerated() {
            let start = Int(n.time * sampleRate)
            let pan = 0.35 + 0.3 * Double(idx % 3) / 2.0
            let gainL = cos(pan * .pi * 0.5)
            let gainR = sin(pan * .pi * 0.5)

            for i in start..<frameCount {
                let t = Double(i - start) / sampleRate
                let attack = min(1.0, t / 0.004)
                let body = sin(2.0 * .pi * n.freq * t) * exp(-t / 0.36)
                let wood = sin(2.0 * .pi * (n.freq * 3.98) * t) * 0.38 * exp(-t / 0.028)
                let val = (body + wood) * attack * 0.48
                intoL[i] += val * gainL
                intoR[i] += val * gainR
            }
        }
    }

    private static func renderClassicDigitalAlarm(intoL: inout [Double], intoR: inout [Double], frameCount: Int) {
        // Refined Braun quartz double-beep pattern
        let pulses: [Double] = [0.00, 0.15, 0.55, 0.70, 1.30, 1.45, 1.85, 2.00]
        let pulseLen = 0.082
        let freq = 2048.0

        for startT in pulses {
            let start = Int(startT * sampleRate)
            let count = Int(pulseLen * sampleRate)
            let edgeSamples = Int(0.006 * sampleRate)
            for j in 0..<count {
                let idx = start + j
                guard idx < frameCount else { break }
                let t = Double(j) / sampleRate
                var env = 1.0
                if j < edgeSamples {
                    env = 0.5 * (1.0 - cos(.pi * Double(j) / Double(edgeSamples)))
                } else if j > count - edgeSamples {
                    env = 0.5 * (1.0 - cos(.pi * Double(count - j) / Double(edgeSamples)))
                }
                let tone = sin(2.0 * .pi * freq * t) * 0.55 + sin(2.0 * .pi * (freq * 2.0) * t) * 0.12
                intoL[idx] += tone * env
                intoR[idx] += tone * env
            }
        }
    }
}

// MARK: - Playback Engine

@MainActor
final class AudioEngine {
    private let engine = AVAudioEngine()
    private let tickPlayer = AVAudioPlayerNode()
    private let bgmPlayer = AVAudioPlayerNode()
    private let alarmPlayer = AVAudioPlayerNode()
    private let bgmMixer = AVAudioMixerNode()
    private let alarmMixer = AVAudioMixerNode()

    private let stereoFormat = AudioSynthesizer.stereoFormat
    private var isGraphConfigured = false

    private let minorTickBuffer: AVAudioPCMBuffer
    private let majorTickBuffer: AVAudioPCMBuffer
    private var bgmCache: [BGMTrack: AVAudioPCMBuffer] = [:]
    private var alarmCache: [AlarmSound: AVAudioPCMBuffer] = [:]

    private var bgmFadeTimer: Timer?
    private var alarmRepeatTimer: Timer?
    private var previewStopTimer: Timer?

    private var isBGMPlaying = false
    private var activeBGMTrack: BGMTrack?
    private var isAlarmPlaying = false

    var masterVolume: Float = 0.85 {
        didSet {
            let clamped = min(max(masterVolume, 0.0), 1.0)
            engine.mainMixerNode.outputVolume = clamped
        }
    }

    init(initialVolume: Float = 0.85) {
        self.minorTickBuffer = AudioSynthesizer.makeDialTickBuffer(isMajor: false)
        self.majorTickBuffer = AudioSynthesizer.makeDialTickBuffer(isMajor: true)
        self.masterVolume = min(max(initialVolume, 0.0), 1.0)

        NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleConfigurationChange()
            }
        }
    }

    func playDialTick(isMajor: Bool) {
        guard ensureEngineRunning() else { return }
        let buf = isMajor ? majorTickBuffer : minorTickBuffer
        tickPlayer.scheduleBuffer(buf, at: nil, options: .interrupts, completionHandler: nil)
        if !tickPlayer.isPlaying {
            tickPlayer.play()
        }
    }

    func startBGM(track: BGMTrack) {
        previewStopTimer?.invalidate()
        previewStopTimer = nil

        guard ensureEngineRunning() else { return }
        let buffer = cachedBGMBuffer(for: track)

        bgmFadeTimer?.invalidate()
        bgmPlayer.stop()
        bgmMixer.outputVolume = 0.0
        bgmPlayer.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
        bgmPlayer.play()

        isBGMPlaying = true
        activeBGMTrack = track
        rampBGMVolume(to: 1.0, duration: 0.8)
    }

    func stopBGM(fadeOut: Bool = true) {
        previewStopTimer?.invalidate()
        previewStopTimer = nil

        guard isBGMPlaying else {
            bgmFadeTimer?.invalidate()
            bgmPlayer.stop()
            return
        }

        isBGMPlaying = false
        activeBGMTrack = nil

        if fadeOut && engine.isRunning {
            rampBGMVolume(to: 0.0, duration: 0.42) { [weak self] in
                self?.bgmPlayer.stop()
            }
        } else {
            bgmFadeTimer?.invalidate()
            bgmPlayer.stop()
            bgmMixer.outputVolume = 0.0
        }
    }

    func switchBGMTrack(_ track: BGMTrack) {
        guard isBGMPlaying, activeBGMTrack != track else { return }
        startBGM(track: track)
    }

    func startRepeatingAlarm(sound: AlarmSound) {
        previewStopTimer?.invalidate()
        previewStopTimer = nil
        alarmRepeatTimer?.invalidate()

        guard ensureEngineRunning() else { return }
        let buffer = cachedAlarmBuffer(for: sound)
        let bufferDuration = Double(buffer.frameLength) / stereoFormat.sampleRate

        alarmMixer.outputVolume = 1.0
        isAlarmPlaying = true

        scheduleAlarmOnce(buffer)

        let interval = bufferDuration + 0.85
        alarmRepeatTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isAlarmPlaying else { return }
                self.scheduleAlarmOnce(buffer)
            }
        }
    }

    func stopAlarm() {
        isAlarmPlaying = false
        alarmRepeatTimer?.invalidate()
        alarmRepeatTimer = nil
        alarmPlayer.stop()
    }

    func previewAlarm(sound: AlarmSound) {
        guard !isAlarmPlaying, ensureEngineRunning() else { return }
        let buffer = cachedAlarmBuffer(for: sound)
        alarmMixer.outputVolume = 1.0
        scheduleAlarmOnce(buffer)
    }

    func previewBGM(track: BGMTrack, resumeMainBGM: Bool = false, mainTrack: BGMTrack? = nil) {
        guard ensureEngineRunning() else { return }
        previewStopTimer?.invalidate()
        let buffer = cachedBGMBuffer(for: track)

        bgmFadeTimer?.invalidate()
        bgmPlayer.stop()
        bgmMixer.outputVolume = 0.0
        bgmPlayer.scheduleBuffer(buffer, at: nil, options: .loops, completionHandler: nil)
        bgmPlayer.play()
        rampBGMVolume(to: 1.0, duration: 0.35)

        previewStopTimer = Timer.scheduledTimer(withTimeInterval: 3.6, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if resumeMainBGM, let mainTrack {
                    self.startBGM(track: mainTrack)
                } else if !self.isBGMPlaying {
                    self.rampBGMVolume(to: 0.0, duration: 0.45) { [weak self] in
                        self?.bgmPlayer.stop()
                    }
                }
            }
        }
    }

    func stopAll() {
        stopAlarm()
        stopBGM(fadeOut: false)
    }

    // MARK: - Helpers

    private func scheduleAlarmOnce(_ buffer: AVAudioPCMBuffer) {
        guard ensureEngineRunning() else { return }
        alarmPlayer.stop()
        alarmPlayer.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        alarmPlayer.play()
    }

    private func cachedBGMBuffer(for track: BGMTrack) -> AVAudioPCMBuffer {
        if let existing = bgmCache[track] {
            return existing
        }
        let generated = AudioSynthesizer.makeBGMBuffer(track: track)
        bgmCache[track] = generated
        return generated
    }

    private func cachedAlarmBuffer(for sound: AlarmSound) -> AVAudioPCMBuffer {
        if let existing = alarmCache[sound] {
            return existing
        }
        let generated = AudioSynthesizer.makeAlarmBuffer(sound: sound)
        alarmCache[sound] = generated
        return generated
    }

    private func rampBGMVolume(to target: Float, duration: Double, completion: (() -> Void)? = nil) {
        bgmFadeTimer?.invalidate()
        let startVol = bgmMixer.outputVolume
        let steps = max(1, Int(duration * 30.0))
        var step = 0

        bgmFadeTimer = Timer.scheduledTimer(withTimeInterval: duration / Double(steps), repeats: true) { [weak self] timer in
            Task { @MainActor [weak self] in
                guard let self else {
                    timer.invalidate()
                    return
                }
                step += 1
                let progress = min(1.0, Float(step) / Float(steps))
                self.bgmMixer.outputVolume = startVol + (target - startVol) * progress
                if step >= steps {
                    timer.invalidate()
                    if self.bgmFadeTimer === timer {
                        self.bgmFadeTimer = nil
                    }
                    completion?()
                }
            }
        }
    }

    @discardableResult
    private func ensureEngineRunning() -> Bool {
        if !isGraphConfigured {
            engine.attach(tickPlayer)
            engine.attach(bgmPlayer)
            engine.attach(alarmPlayer)
            engine.attach(bgmMixer)
            engine.attach(alarmMixer)

            engine.connect(tickPlayer, to: engine.mainMixerNode, format: stereoFormat)
            engine.connect(bgmPlayer, to: bgmMixer, format: stereoFormat)
            engine.connect(bgmMixer, to: engine.mainMixerNode, format: stereoFormat)
            engine.connect(alarmPlayer, to: alarmMixer, format: stereoFormat)
            engine.connect(alarmMixer, to: engine.mainMixerNode, format: stereoFormat)

            engine.mainMixerNode.outputVolume = masterVolume
            isGraphConfigured = true
        }

        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                return false
            }
        }
        return true
    }

    private func handleConfigurationChange() {
        if isBGMPlaying, let track = activeBGMTrack {
            startBGM(track: track)
        }
    }
}
