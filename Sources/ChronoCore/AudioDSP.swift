import Foundation

/// Pure-Swift PCM synthesis for Chrono's tick sounds and completion chimes.
///
/// All generated buffers are mono 32-bit floating-point samples in `[-1.0, 1.0]`,
/// strictly finite, peak-normalized safely below clipping (`<= 0.9`), and tapered
/// with smooth attack/release envelopes to avoid DC pops and boundary clicks.
public enum AudioDSP {
    public static let sampleRate: Double = 44_100

    private static let maxPeak: Double = 0.9
    private static let twoPi: Double = 2.0 * Double.pi

    public static func tickSamples(
        for sound: TickSound,
        isTock: Bool = false,
        sampleRate: Double = AudioDSP.sampleRate
    ) -> [Float] {
        guard sound != .silent, sampleRate.isFinite, sampleRate > 0 else {
            return []
        }

        switch sound {
        case .mechanicalClock:
            return mechanicalClockSamples(isTock: isTock, sampleRate: sampleRate)
        case .woodenMetronome:
            return woodenMetronomeSamples(sampleRate: sampleRate)
        case .softTactileClick:
            return softTactileClickSamples(sampleRate: sampleRate)
        case .vintageKitchenTimer:
            return vintageKitchenTimerSamples(sampleRate: sampleRate)
        case .gentleWaterDrop:
            return gentleWaterDropSamples(sampleRate: sampleRate)
        case .silent:
            return []
        }
    }

    public static func chimeSamples(
        for sound: ChimeSound,
        sampleRate: Double = AudioDSP.sampleRate
    ) -> [Float] {
        guard sound != .silent, sampleRate.isFinite, sampleRate > 0 else {
            return []
        }

        switch sound {
        case .classicBell:
            return classicBellSamples(sampleRate: sampleRate)
        case .softChime:
            return softChimeSamples(sampleRate: sampleRate)
        case .warmMarimba:
            return warmMarimbaSamples(sampleRate: sampleRate)
        case .silent:
            return []
        }
    }

    // MARK: - Tick Synthesizers

    private static func mechanicalClockSamples(isTock: Bool, sampleRate: Double) -> [Float] {
        let duration = 0.050
        let count = sampleCount(duration: duration, sampleRate: sampleRate)
        guard count > 0 else { return [] }

        let primaryFreq: Double = isTock ? 1_580 : 2_250
        let secondaryFreq: Double = isTock ? 2_650 : 3_700
        let tertiaryFreq: Double = isTock ? 3_850 : 5_200
        let bounceOffset: Double = isTock ? 0.0110 : 0.0085
        let bounceFreq: Double = isTock ? 2_100 : 2_950

        let tau1: Double = isTock ? 0.0036 : 0.0026
        let tau2: Double = isTock ? 0.0023 : 0.0017
        let tau3: Double = isTock ? 0.0015 : 0.0011
        let tauBounce: Double = isTock ? 0.0024 : 0.0018
        let noiseTau: Double = isTock ? 0.0018 : 0.0014

        let noiseHP = OnePoleHighPass(cutoffHz: isTock ? 1_200 : 1_800, sampleRate: sampleRate)
        let noiseLP = OnePoleLowPass(cutoffHz: isTock ? 4_800 : 6_500, sampleRate: sampleRate)
        var noise = SeededNoise(seed: isTock ? 0x4348_524E_0001_0002 : 0x4348_524E_0001_0001)

        let noiseWeight: Double = isTock ? 0.50 : 0.65
        let bounceAmp: Double = isTock ? 0.22 : 0.28
        let nyquistGuard = sampleRate * 0.45

        var raw = [Double](repeating: 0.0, count: count)
        for index in 0..<count {
            let t = Double(index) / sampleRate
            let attack = 1.0 - exp(-t / 0.00025)

            var sample = 0.0
            if primaryFreq < nyquistGuard {
                sample += 0.68 * sin(twoPi * primaryFreq * t) * exp(-t / tau1)
            }
            if secondaryFreq < nyquistGuard {
                sample += 0.44 * sin(twoPi * secondaryFreq * t) * exp(-t / tau2)
            }
            if tertiaryFreq < nyquistGuard {
                sample += 0.24 * sin(twoPi * tertiaryFreq * t) * exp(-t / tau3)
            }

            let burst = noise.next() * exp(-t / noiseTau)
            sample += noiseWeight * noiseLP.process(noiseHP.process(burst))
            sample *= attack

            if t >= bounceOffset, bounceFreq < nyquistGuard {
                let bt = t - bounceOffset
                let bounceAttack = 1.0 - exp(-bt / 0.0003)
                sample += bounceAmp * sin(twoPi * bounceFreq * bt) * exp(-bt / tauBounce) * bounceAttack
            }

            raw[index] = sample
        }

        return finalize(
            raw,
            targetPeak: isTock ? 0.66 : 0.80,
            fadeInSeconds: 0.00035,
            fadeOutSeconds: 0.004,
            sampleRate: sampleRate
        )
    }

    private static func woodenMetronomeSamples(sampleRate: Double) -> [Float] {
        let duration = 0.065
        let count = sampleCount(duration: duration, sampleRate: sampleRate)
        guard count > 0 else { return [] }

        let baseFreq = 900.0
        let overtone1Freq = baseFreq * 1.56
        let overtone2Freq = baseFreq * 2.58
        let nyquistGuard = sampleRate * 0.45

        let noiseHP = OnePoleHighPass(cutoffHz: 500, sampleRate: sampleRate)
        let noiseLP = OnePoleLowPass(cutoffHz: 2_400, sampleRate: sampleRate)
        var noise = SeededNoise(seed: 0x4348_524E_0002_0001)

        var phase = 0.0
        var raw = [Double](repeating: 0.0, count: count)

        for index in 0..<count {
            let t = Double(index) / sampleRate
            let attack = 1.0 - exp(-t / 0.0005)
            // Brief downward pitch chirp mimics a mallet strike on a hollow woodblock.
            let instantFreq = baseFreq * (1.0 + 0.16 * exp(-t / 0.0035))
            phase += twoPi * instantFreq / sampleRate

            var sample = 0.0
            if instantFreq < nyquistGuard {
                sample += 0.90 * sin(phase) * exp(-t / 0.0115)
            }
            if overtone1Freq < nyquistGuard {
                sample += 0.45 * sin(twoPi * overtone1Freq * t) * exp(-t / 0.0075)
            }
            if overtone2Freq < nyquistGuard {
                sample += 0.22 * sin(twoPi * overtone2Freq * t) * exp(-t / 0.0045)
            }

            let knock = noise.next() * exp(-t / 0.0018)
            sample += 0.35 * noiseLP.process(noiseHP.process(knock))
            raw[index] = sample * attack
        }

        return finalize(
            raw,
            targetPeak: 0.82,
            fadeInSeconds: 0.0005,
            fadeOutSeconds: 0.006,
            sampleRate: sampleRate
        )
    }

    private static func softTactileClickSamples(sampleRate: Double) -> [Float] {
        let duration = 0.032
        let count = sampleCount(duration: duration, sampleRate: sampleRate)
        guard count > 0 else { return [] }

        let nyquistGuard = sampleRate * 0.45
        let popLP1 = OnePoleLowPass(cutoffHz: 1_350, sampleRate: sampleRate)
        let popLP2 = OnePoleLowPass(cutoffHz: 1_350, sampleRate: sampleRate)
        let outputLP = OnePoleLowPass(cutoffHz: 1_500, sampleRate: sampleRate)
        var noise = SeededNoise(seed: 0x4348_524E_0003_0001)

        var raw = [Double](repeating: 0.0, count: count)
        for index in 0..<count {
            let t = Double(index) / sampleRate
            let attack = 1.0 - exp(-t / 0.0012)

            var sample = 0.0
            if 420.0 < nyquistGuard {
                sample += 1.0 * sin(twoPi * 420.0 * t) * exp(-t / 0.0052)
            }
            if 780.0 < nyquistGuard {
                sample += 0.30 * sin(twoPi * 780.0 * t) * exp(-t / 0.0032)
            }

            let burst = noise.next() * exp(-t / 0.0012)
            let mutedPop = popLP2.process(popLP1.process(burst))
            sample += 0.35 * mutedPop

            raw[index] = outputLP.process(sample * attack)
        }

        return finalize(
            raw,
            targetPeak: 0.56,
            fadeInSeconds: 0.0010,
            fadeOutSeconds: 0.005,
            sampleRate: sampleRate
        )
    }

    private static func vintageKitchenTimerSamples(sampleRate: Double) -> [Float] {
        let duration = 0.055
        let count = sampleCount(duration: duration, sampleRate: sampleRate)
        guard count > 0 else { return [] }

        let partials: [(freq: Double, amp: Double, tau: Double)] = [
            (2_920, 0.65, 0.0058),
            (4_410, 0.55, 0.0044),
            (6_190, 0.38, 0.0032),
            (8_040, 0.22, 0.0022)
        ]
        let nyquistGuard = sampleRate * 0.45
        let noiseHP = OnePoleHighPass(cutoffHz: 2_600, sampleRate: sampleRate)
        var noise = SeededNoise(seed: 0x4348_524E_0004_0001)
        let bounceOffset = 0.0072

        var raw = [Double](repeating: 0.0, count: count)
        for index in 0..<count {
            let t = Double(index) / sampleRate
            let attack = 1.0 - exp(-t / 0.00045)

            var sample = 0.0
            for partial in partials where partial.freq < nyquistGuard {
                sample += partial.amp * sin(twoPi * partial.freq * t) * exp(-t / partial.tau)
            }

            let click = noise.next() * exp(-t / 0.0012)
            sample += 0.55 * noiseHP.process(click)
            sample *= attack

            if t >= bounceOffset, 4_410.0 < nyquistGuard {
                let bt = t - bounceOffset
                let bounceAttack = 1.0 - exp(-bt / 0.0003)
                sample += 0.20 * sin(twoPi * 4_410.0 * bt) * exp(-bt / 0.0028) * bounceAttack
            }

            raw[index] = sample
        }

        return finalize(
            raw,
            targetPeak: 0.78,
            fadeInSeconds: 0.0008,
            fadeOutSeconds: 0.005,
            sampleRate: sampleRate
        )
    }

    private static func gentleWaterDropSamples(sampleRate: Double) -> [Float] {
        let duration = 0.095
        let count = sampleCount(duration: duration, sampleRate: sampleRate)
        guard count > 0 else { return [] }

        let startFreq = 460.0
        let endFreq = 960.0
        let nyquistGuard = sampleRate * 0.45

        var phase = 0.0
        var raw = [Double](repeating: 0.0, count: count)

        for index in 0..<count {
            let t = Double(index) / sampleRate
            let progress = min(max(t / duration, 0.0), 1.0)
            // Ease-out upward pitch glide evokes a water droplet cavity resonance.
            let instantFreq = startFreq + (endFreq - startFreq) * (1.0 - pow(1.0 - progress, 2.2))
            phase += twoPi * instantFreq / sampleRate

            let attackProgress = min(t / 0.012, 1.0)
            let attack = sin(attackProgress * Double.pi * 0.5)
            let decay = exp(-max(0.0, t - 0.008) / 0.022)
            let envelope = attack * decay

            var sample = 0.0
            if instantFreq < nyquistGuard {
                sample += sin(phase)
            }
            if instantFreq * 2.0 < nyquistGuard {
                sample += 0.12 * sin(2.0 * phase)
            }

            raw[index] = sample * envelope
        }

        return finalize(
            raw,
            targetPeak: 0.72,
            fadeInSeconds: 0.002,
            fadeOutSeconds: 0.012,
            sampleRate: sampleRate
        )
    }

    // MARK: - Chime Synthesizers

    private static func classicBellSamples(sampleRate: Double) -> [Float] {
        let duration = 1.50
        let count = sampleCount(duration: duration, sampleRate: sampleRate)
        guard count > 0 else { return [] }

        let fundamental = 587.33 // D5
        let partials: [(ratio: Double, amp: Double, tau: Double)] = [
            (0.50, 0.22, 0.62),
            (1.00, 1.00, 0.48),
            (2.00, 0.52, 0.35),
            (2.40, 0.24, 0.25),
            (3.00, 0.28, 0.21),
            (4.18, 0.14, 0.13)
        ]
        let nyquistGuard = sampleRate * 0.45

        var raw = [Double](repeating: 0.0, count: count)
        for index in 0..<count {
            let t = Double(index) / sampleRate
            let attack = 1.0 - exp(-t / 0.0018)

            var sample = 0.0
            for partial in partials {
                let freq = fundamental * partial.ratio
                guard freq < nyquistGuard else { continue }
                sample += partial.amp * sin(twoPi * freq * t) * exp(-t / partial.tau)
            }

            raw[index] = sample * attack
        }

        return finalize(
            raw,
            targetPeak: 0.84,
            fadeInSeconds: 0.002,
            fadeOutSeconds: 0.045,
            sampleRate: sampleRate
        )
    }

    private static func softChimeSamples(sampleRate: Double) -> [Float] {
        let duration = 1.35
        let count = sampleCount(duration: duration, sampleRate: sampleRate)
        guard count > 0 else { return [] }

        let voices: [(freq: Double, onset: Double, amp: Double, tau: Double)] = [
            (523.25, 0.000, 0.75, 0.42),   // C5
            (783.99, 0.055, 0.62, 0.38),   // G5
            (1_046.50, 0.095, 0.30, 0.34), // C6
            (1_318.51, 0.135, 0.32, 0.32)  // E6
        ]
        let nyquistGuard = sampleRate * 0.45

        var raw = [Double](repeating: 0.0, count: count)
        for index in 0..<count {
            let t = Double(index) / sampleRate
            var sample = 0.0

            for voice in voices where t >= voice.onset && voice.freq < nyquistGuard {
                let dt = t - voice.onset
                let swell = 1.0 - exp(-dt / 0.026)
                let decay = exp(-dt / voice.tau)
                let shimmer = 1.0 + 0.05 * sin(twoPi * 5.2 * dt)
                sample += voice.amp * sin(twoPi * voice.freq * dt) * swell * decay * shimmer
            }

            raw[index] = sample
        }

        return finalize(
            raw,
            targetPeak: 0.78,
            fadeInSeconds: 0.008,
            fadeOutSeconds: 0.060,
            sampleRate: sampleRate
        )
    }

    private static func warmMarimbaSamples(sampleRate: Double) -> [Float] {
        let duration = 1.25
        let count = sampleCount(duration: duration, sampleRate: sampleRate)
        guard count > 0 else { return [] }

        let notes: [(freq: Double, onset: Double, amp: Double)] = [
            (523.25, 0.00, 0.90), // C5
            (659.25, 0.14, 0.95), // E5
            (783.99, 0.28, 1.00)  // G5
        ]
        let nyquistGuard = sampleRate * 0.45

        var raw = [Double](repeating: 0.0, count: count)
        for index in 0..<count {
            let t = Double(index) / sampleRate
            var sample = 0.0

            for note in notes where t >= note.onset {
                let dt = t - note.onset
                let attack = 1.0 - exp(-dt / 0.0032)

                var noteSample = 0.0
                if note.freq < nyquistGuard {
                    noteSample += sin(twoPi * note.freq * dt) * exp(-dt / 0.24)
                }
                // Classic rosewood marimba bar resonance emphasizes the 4th harmonic.
                let fourthHarmonic = note.freq * 4.0
                if fourthHarmonic < nyquistGuard {
                    noteSample += 0.30 * sin(twoPi * fourthHarmonic * dt) * exp(-dt / 0.045)
                }
                let malletOver = note.freq * 10.0
                if malletOver < nyquistGuard {
                    noteSample += 0.06 * sin(twoPi * malletOver * dt) * exp(-dt / 0.009)
                }

                sample += note.amp * noteSample * attack
            }

            raw[index] = sample
        }

        return finalize(
            raw,
            targetPeak: 0.84,
            fadeInSeconds: 0.002,
            fadeOutSeconds: 0.050,
            sampleRate: sampleRate
        )
    }

    // MARK: - Helpers

    private static func sampleCount(duration: Double, sampleRate: Double) -> Int {
        let count = Int((duration * sampleRate).rounded())
        return max(count, 0)
    }

    private static func finalize(
        _ raw: [Double],
        targetPeak: Double,
        fadeInSeconds: Double,
        fadeOutSeconds: Double,
        sampleRate: Double
    ) -> [Float] {
        guard !raw.isEmpty else { return [] }

        let count = raw.count
        let fadeInSamples = min(max(Int((fadeInSeconds * sampleRate).rounded()), 1), count / 2)
        let fadeOutSamples = min(max(Int((fadeOutSeconds * sampleRate).rounded()), 1), count / 2)

        var shaped = [Double](repeating: 0.0, count: count)
        var peak = 0.0

        for index in 0..<count {
            var value = raw[index].isFinite ? raw[index] : 0.0

            if fadeInSamples > 0 && index < fadeInSamples {
                let ratio = Double(index) / Double(fadeInSamples)
                value *= 0.5 * (1.0 - cos(Double.pi * ratio))
            }

            let distanceFromEnd = (count - 1) - index
            if fadeOutSamples > 0 && distanceFromEnd < fadeOutSamples {
                let ratio = Double(distanceFromEnd) / Double(fadeOutSamples)
                value *= 0.5 * (1.0 - cos(Double.pi * ratio))
            }

            shaped[index] = value
            let magnitude = abs(value)
            if magnitude > peak {
                peak = magnitude
            }
        }

        guard peak > 1e-9 else {
            return [Float](repeating: 0.0, count: count)
        }

        let safeTarget = min(max(targetPeak, 0.0), maxPeak)
        let gain = safeTarget / peak

        var output = [Float](repeating: 0.0, count: count)
        for index in 0..<count {
            let scaled = Float(shaped[index] * gain)
            if scaled.isFinite {
                output[index] = min(max(scaled, -1.0), 1.0)
            } else {
                output[index] = 0.0
            }
        }
        return output
    }
}

private struct SeededNoise {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
    }

    mutating func next() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z = z ^ (z >> 31)
        let unit = Double(z >> 11) / Double(1 << 53)
        return unit * 2.0 - 1.0
    }
}

private final class OnePoleLowPass {
    private let alpha: Double
    private var previousOutput: Double = 0.0

    init(cutoffHz: Double, sampleRate: Double) {
        let clampedCutoff = min(max(cutoffHz, 1.0), sampleRate * 0.42)
        let rc = 1.0 / (2.0 * Double.pi * clampedCutoff)
        let dt = 1.0 / sampleRate
        self.alpha = dt / (rc + dt)
    }

    func process(_ input: Double) -> Double {
        let output = previousOutput + alpha * (input - previousOutput)
        previousOutput = output
        return output
    }
}

private final class OnePoleHighPass {
    private let alpha: Double
    private var previousInput: Double = 0.0
    private var previousOutput: Double = 0.0

    init(cutoffHz: Double, sampleRate: Double) {
        let clampedCutoff = min(max(cutoffHz, 1.0), sampleRate * 0.42)
        let rc = 1.0 / (2.0 * Double.pi * clampedCutoff)
        let dt = 1.0 / sampleRate
        self.alpha = rc / (rc + dt)
    }

    func process(_ input: Double) -> Double {
        let output = alpha * (previousOutput + input - previousInput)
        previousInput = input
        previousOutput = output
        return output
    }
}
