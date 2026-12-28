import ChronoCore
import Foundation
import XCTest

final class AudioDSPTests: XCTestCase {
    func testSilentSoundsReturnEmptyBuffers() {
        XCTAssertTrue(AudioDSP.tickSamples(for: .silent, isTock: false).isEmpty)
        XCTAssertTrue(AudioDSP.tickSamples(for: .silent, isTock: true).isEmpty)
        XCTAssertTrue(AudioDSP.chimeSamples(for: .silent).isEmpty)
    }

    func testAllNonSilentTickSoundsProduceValidDistinctNormalizedSamples() {
        let nonSilentTicks = TickSound.allCases.filter { $0 != .silent }
        XCTAssertEqual(nonSilentTicks.count, 5)

        var rendered: [TickSound: [Float]] = [:]

        for sound in nonSilentTicks {
            let samples = AudioDSP.tickSamples(for: sound)
            XCTAssertFalse(samples.isEmpty, "Expected samples for \(sound)")
            assertValidNormalizedBuffer(samples, label: "tick.\(sound.rawValue)")

            let peak = samples.map { abs($0) }.max() ?? 0
            XCTAssertGreaterThan(peak, 0.1, "Peak too quiet for \(sound)")
            XCTAssertLessThanOrEqual(peak, 0.9, "Peak exceeded headroom for \(sound)")

            rendered[sound] = samples
        }

        for i in 0..<nonSilentTicks.count {
            for j in (i + 1)..<nonSilentTicks.count {
                let lhs = nonSilentTicks[i]
                let rhs = nonSilentTicks[j]
                XCTAssertNotEqual(rendered[lhs], rendered[rhs], "Expected \(lhs) and \(rhs) to be distinct")
            }
        }
    }

    func testMechanicalClockTickAndTockAreMeasurablyDistinct() {
        let tick = AudioDSP.tickSamples(for: .mechanicalClock, isTock: false)
        let tock = AudioDSP.tickSamples(for: .mechanicalClock, isTock: true)

        XCTAssertFalse(tick.isEmpty)
        XCTAssertEqual(tick.count, tock.count)
        assertValidNormalizedBuffer(tick, label: "mechanicalClock.tick")
        assertValidNormalizedBuffer(tock, label: "mechanicalClock.tock")
        XCTAssertNotEqual(tick, tock)

        let meanAbsDifference = zip(tick, tock)
            .map { Double(abs($0 - $1)) }
            .reduce(0.0, +) / Double(tick.count)
        XCTAssertGreaterThan(meanAbsDifference, 0.01, "Tick and tock should be measurably distinct")

        let tickPeak = tick.map { abs($0) }.max() ?? 0
        let tockPeak = tock.map { abs($0) }.max() ?? 0
        XCTAssertGreaterThan(abs(tickPeak - tockPeak), 0.05)
    }

    func testAllNonSilentChimeSoundsProduceValidDistinctNormalizedSamples() {
        let nonSilentChimes = ChimeSound.allCases.filter { $0 != .silent }
        XCTAssertEqual(nonSilentChimes.count, 3)

        var rendered: [ChimeSound: [Float]] = [:]

        for sound in nonSilentChimes {
            let samples = AudioDSP.chimeSamples(for: sound)
            XCTAssertFalse(samples.isEmpty, "Expected samples for \(sound)")
            assertValidNormalizedBuffer(samples, label: "chime.\(sound.rawValue)")

            let durationSeconds = Double(samples.count) / AudioDSP.sampleRate
            XCTAssertGreaterThanOrEqual(durationSeconds, 1.0, "Chime \(sound) too short")
            XCTAssertLessThanOrEqual(durationSeconds, 2.0, "Chime \(sound) too long")

            let peak = samples.map { abs($0) }.max() ?? 0
            XCTAssertGreaterThan(peak, 0.2, "Peak too quiet for \(sound)")
            XCTAssertLessThanOrEqual(peak, 0.9, "Peak exceeded headroom for \(sound)")

            rendered[sound] = samples
        }

        for i in 0..<nonSilentChimes.count {
            for j in (i + 1)..<nonSilentChimes.count {
                let lhs = nonSilentChimes[i]
                let rhs = nonSilentChimes[j]
                XCTAssertNotEqual(rendered[lhs], rendered[rhs], "Expected \(lhs) and \(rhs) to be distinct")
            }
        }
    }

    func testSmoothStartAndEndEnvelopesPreventClicks() {
        for sound in TickSound.allCases where sound != .silent {
            let variations: [Bool] = sound == .mechanicalClock ? [false, true] : [false]
            for isTock in variations {
                let samples = AudioDSP.tickSamples(for: sound, isTock: isTock)
                assertSmoothBoundaries(samples, label: "tick.\(sound.rawValue).tock=\(isTock)")
            }
        }

        for sound in ChimeSound.allCases where sound != .silent {
            let samples = AudioDSP.chimeSamples(for: sound)
            assertSmoothBoundaries(samples, label: "chime.\(sound.rawValue)")
        }
    }

    func testCustomAndInvalidSampleRates() {
        let fullRate = AudioDSP.tickSamples(for: .gentleWaterDrop, sampleRate: 44_100)
        let halfRate = AudioDSP.tickSamples(for: .gentleWaterDrop, sampleRate: 22_050)
        XCTAssertLessThanOrEqual(abs(halfRate.count - fullRate.count / 2), 2)
        assertValidNormalizedBuffer(halfRate, label: "halfRate.gentleWaterDrop")

        let invalidRates: [Double] = [0, -44_100, .nan, .infinity, -.infinity]
        for rate in invalidRates {
            XCTAssertTrue(AudioDSP.tickSamples(for: .mechanicalClock, sampleRate: rate).isEmpty)
            XCTAssertTrue(AudioDSP.chimeSamples(for: .classicBell, sampleRate: rate).isEmpty)
        }
    }

    func testSynthesisIsDeterministic() {
        XCTAssertEqual(
            AudioDSP.tickSamples(for: .mechanicalClock, isTock: false),
            AudioDSP.tickSamples(for: .mechanicalClock, isTock: false)
        )
        XCTAssertEqual(
            AudioDSP.chimeSamples(for: .warmMarimba),
            AudioDSP.chimeSamples(for: .warmMarimba)
        )
    }

    // MARK: - Helpers

    private func assertValidNormalizedBuffer(
        _ samples: [Float],
        label: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        for sample in samples {
            XCTAssertTrue(sample.isFinite, "Non-finite sample in \(label)", file: file, line: line)
            XCTAssertGreaterThanOrEqual(sample, -1.0, "Sample below -1.0 in \(label)", file: file, line: line)
            XCTAssertLessThanOrEqual(sample, 1.0, "Sample above 1.0 in \(label)", file: file, line: line)
        }
    }

    private func assertSmoothBoundaries(
        _ samples: [Float],
        label: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        guard let first = samples.first, let last = samples.last else {
            XCTFail("Empty buffer for \(label)", file: file, line: line)
            return
        }

        XCTAssertLessThan(abs(first), 0.005, "Start click in \(label)", file: file, line: line)
        XCTAssertLessThan(abs(last), 0.005, "End click in \(label)", file: file, line: line)

        let tailCount = min(samples.count, Int(AudioDSP.sampleRate * 0.002))
        let tail = samples.suffix(tailCount)
        let tailRMS = sqrt(tail.map { Double($0 * $0) }.reduce(0.0, +) / Double(max(tailCount, 1)))
        XCTAssertLessThan(tailRMS, 0.02, "Tail RMS too high in \(label): \(tailRMS)", file: file, line: line)

        let boundarySteps = min(samples.count - 1, 5)
        for index in 1...boundarySteps {
            XCTAssertLessThan(
                abs(samples[index] - samples[index - 1]),
                0.05,
                "Abrupt onset step in \(label) at index \(index)",
                file: file,
                line: line
            )
            let tailIndex = samples.count - index
            XCTAssertLessThan(
                abs(samples[tailIndex] - samples[tailIndex - 1]),
                0.05,
                "Abrupt release step in \(label) at index \(tailIndex)",
                file: file,
                line: line
            )
        }
    }
}
