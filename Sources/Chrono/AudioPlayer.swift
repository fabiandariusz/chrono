import AVFoundation
import ChronoCore
import Foundation

@MainActor
final class AudioPlayer {
    private struct TickCacheKey: Hashable {
        let sound: TickSound
        let isTock: Bool
    }

    private let engine = AVAudioEngine()
    private let tickNode = AVAudioPlayerNode()
    private let chimeNode = AVAudioPlayerNode()
    private let audioFormat = AVAudioFormat(standardFormatWithSampleRate: AudioDSP.sampleRate, channels: 1)!

    private var isEngineConfigured = false
    private var tickBuffers: [TickCacheKey: AVAudioPCMBuffer] = [:]
    private var chimeBuffers: [ChimeSound: AVAudioPCMBuffer] = [:]

    private var currentTickSound: TickSound = .silent
    private var currentTickVolume: Double = 0.0
    private var isTickingActive = false
    private var isTock = false
    private var tickTask: Task<Void, Never>?
    private var tickLoopToken: UInt64 = 0

    private var isChimePlaying = false
    private var chimeStopTask: Task<Void, Never>?
    private var chimeToken: UInt64 = 0

    private var isPreviewingTick = false
    private var previewTickTask: Task<Void, Never>?
    private var previewTickToken: UInt64 = 0

    func syncTicking(
        isRunning: Bool,
        phase: TimerPhase,
        tickSound: TickSound,
        tickVolume: Double,
        tickDuringBreaks: Bool
    ) {
        let clampedVolume = Self.clampVolume(tickVolume)
        currentTickSound = tickSound
        currentTickVolume = clampedVolume
        tickNode.volume = Float(clampedVolume)

        let shouldTick = isRunning
            && tickSound != .silent
            && (phase == .focus || tickDuringBreaks)
            && clampedVolume > 0.0

        if shouldTick {
            isTickingActive = true
            if tickTask == nil {
                startTickLoop()
            }
        } else {
            stopTickLoop()
            stopEngineIfIdle()
        }
    }

    func playChime(sound: ChimeSound, volume: Double) {
        let clampedVolume = Self.clampVolume(volume)
        guard sound != .silent, clampedVolume > 0.0 else { return }

        guard let buffer = chimeBuffer(for: sound), ensureEngineRunning() else {
            return
        }

        chimeToken &+= 1
        let token = chimeToken
        chimeStopTask?.cancel()
        chimeStopTask = nil

        isChimePlaying = true
        chimeNode.volume = Float(clampedVolume)
        if !chimeNode.isPlaying {
            chimeNode.play()
        }
        chimeNode.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)

        let durationSeconds = Double(buffer.frameLength) / buffer.format.sampleRate
        let stopDelay = Duration.milliseconds(Int(((durationSeconds + 0.15) * 1_000.0).rounded()))

        chimeStopTask = Task { [weak self] in
            try? await Task.sleep(for: stopDelay)
            guard !Task.isCancelled, let self, self.chimeToken == token else { return }
            self.isChimePlaying = false
            self.chimeStopTask = nil
            self.stopEngineIfIdle()
        }
    }

    func previewTick(sound: TickSound, volume: Double) {
        let clampedVolume = Self.clampVolume(volume)
        cancelTickPreview()

        guard sound != .silent, clampedVolume > 0.0 else {
            stopEngineIfIdle()
            return
        }

        guard let firstBuffer = tickBuffer(for: sound, isTock: false), ensureEngineRunning() else {
            return
        }

        previewTickToken &+= 1
        let token = previewTickToken
        isPreviewingTick = true

        scheduleTick(buffer: firstBuffer, volume: clampedVolume)

        if sound == .mechanicalClock, let tockBuffer = tickBuffer(for: .mechanicalClock, isTock: true) {
            let tockDuration = Double(tockBuffer.frameLength) / tockBuffer.format.sampleRate
            let tailDelay = Duration.milliseconds(Int(((tockDuration + 0.12) * 1_000.0).rounded()))

            previewTickTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(420))
                guard !Task.isCancelled, self?.previewTickToken == token else { return }
                if let strongSelf = self, strongSelf.ensureEngineRunning() {
                    strongSelf.scheduleTick(buffer: tockBuffer, volume: clampedVolume)
                }

                try? await Task.sleep(for: tailDelay)
                guard !Task.isCancelled, let self, self.previewTickToken == token else { return }
                self.isPreviewingTick = false
                self.previewTickTask = nil
                self.stopEngineIfIdle()
            }
        } else {
            let tickDuration = Double(firstBuffer.frameLength) / firstBuffer.format.sampleRate
            let tailDelay = Duration.milliseconds(Int(((tickDuration + 0.12) * 1_000.0).rounded()))

            previewTickTask = Task { [weak self] in
                try? await Task.sleep(for: tailDelay)
                guard !Task.isCancelled, let self, self.previewTickToken == token else { return }
                self.isPreviewingTick = false
                self.previewTickTask = nil
                self.stopEngineIfIdle()
            }
        }
    }

    func previewChime(sound: ChimeSound, volume: Double) {
        let clampedVolume = Self.clampVolume(volume)
        guard sound != .silent, clampedVolume > 0.0 else {
            cancelChimeStopWait()
            chimeNode.stop()
            isChimePlaying = false
            stopEngineIfIdle()
            return
        }
        playChime(sound: sound, volume: clampedVolume)
    }

    func stopAll() {
        stopTickLoop()
        cancelTickPreview()
        cancelChimeStopWait()
        isChimePlaying = false

        tickNode.stop()
        chimeNode.stop()
        if engine.isRunning {
            engine.stop()
        }
    }

    // MARK: - Scheduling & Engine Lifecycle

    private func startTickLoop() {
        stopTickLoop()
        isTickingActive = true
        isTock = false
        tickLoopToken &+= 1
        let token = tickLoopToken

        tickTask = Task { [weak self] in
            let clock = ContinuousClock()
            var nextBeat = clock.now.advanced(by: .seconds(1))

            while !Task.isCancelled {
                try? await clock.sleep(until: nextBeat, tolerance: .milliseconds(25))
                guard !Task.isCancelled,
                      let self,
                      self.tickLoopToken == token,
                      self.isTickingActive else {
                    break
                }

                self.playCurrentTickBeat()

                nextBeat = nextBeat.advanced(by: .seconds(1))
                if nextBeat < clock.now {
                    nextBeat = clock.now.advanced(by: .seconds(1))
                }
            }

            if let self, self.tickLoopToken == token {
                self.tickTask = nil
            }
        }
    }

    private func stopTickLoop() {
        tickLoopToken &+= 1
        tickTask?.cancel()
        tickTask = nil
        isTickingActive = false
        isTock = false
        if !isPreviewingTick {
            tickNode.stop()
        }
    }

    private func cancelTickPreview() {
        previewTickToken &+= 1
        previewTickTask?.cancel()
        previewTickTask = nil
        isPreviewingTick = false
    }

    private func cancelChimeStopWait() {
        chimeToken &+= 1
        chimeStopTask?.cancel()
        chimeStopTask = nil
    }

    private func playCurrentTickBeat() {
        guard currentTickSound != .silent, currentTickVolume > 0.0 else {
            return
        }

        let useTock = isTock
        isTock.toggle()

        guard let buffer = tickBuffer(for: currentTickSound, isTock: useTock),
              ensureEngineRunning() else {
            return
        }

        scheduleTick(buffer: buffer, volume: currentTickVolume)
    }

    private func scheduleTick(buffer: AVAudioPCMBuffer, volume: Double) {
        tickNode.volume = Float(volume)
        if !tickNode.isPlaying {
            tickNode.play()
        }
        tickNode.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
    }

    private func configureEngineIfNeeded() {
        guard !isEngineConfigured else { return }
        engine.attach(tickNode)
        engine.attach(chimeNode)
        engine.connect(tickNode, to: engine.mainMixerNode, format: audioFormat)
        engine.connect(chimeNode, to: engine.mainMixerNode, format: audioFormat)
        isEngineConfigured = true
    }

    private func ensureEngineRunning() -> Bool {
        configureEngineIfNeeded()
        if engine.isRunning {
            return true
        }
        engine.prepare()
        guard (try? engine.start()) != nil else {
            return false
        }
        return engine.isRunning
    }

    private func stopEngineIfIdle() {
        guard !isTickingActive && !isChimePlaying && !isPreviewingTick else {
            return
        }
        tickNode.stop()
        chimeNode.stop()
        if engine.isRunning {
            engine.stop()
        }
    }

    // MARK: - Buffer Caching

    private func tickBuffer(for sound: TickSound, isTock: Bool) -> AVAudioPCMBuffer? {
        guard sound != .silent else { return nil }
        let resolvedTock = sound == .mechanicalClock ? isTock : false
        let key = TickCacheKey(sound: sound, isTock: resolvedTock)
        if let cached = tickBuffers[key] {
            return cached
        }
        let samples = AudioDSP.tickSamples(for: sound, isTock: resolvedTock)
        guard let buffer = makePCMBuffer(from: samples) else { return nil }
        tickBuffers[key] = buffer
        return buffer
    }

    private func chimeBuffer(for sound: ChimeSound) -> AVAudioPCMBuffer? {
        guard sound != .silent else { return nil }
        if let cached = chimeBuffers[sound] {
            return cached
        }
        let samples = AudioDSP.chimeSamples(for: sound)
        guard let buffer = makePCMBuffer(from: samples) else { return nil }
        chimeBuffers[sound] = buffer
        return buffer
    }

    private func makePCMBuffer(from samples: [Float]) -> AVAudioPCMBuffer? {
        guard !samples.isEmpty else { return nil }
        let frameCount = AVAudioFrameCount(samples.count)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: audioFormat, frameCapacity: frameCount),
              let channelData = buffer.floatChannelData?[0] else {
            return nil
        }

        buffer.frameLength = frameCount
        samples.withUnsafeBufferPointer { source in
            guard let baseAddress = source.baseAddress else { return }
            channelData.update(from: baseAddress, count: samples.count)
        }
        return buffer
    }

    private static func clampVolume(_ value: Double) -> Double {
        guard value.isFinite else { return 0.0 }
        return min(max(value, 0.0), 1.0)
    }
}
