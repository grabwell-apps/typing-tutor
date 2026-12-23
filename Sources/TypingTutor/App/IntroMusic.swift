import AVFoundation
import TypingTutorCore

/// A short original intro tune, synthesised when played: a rising arpeggio that lands on a soft chord, about
/// three seconds long. No recorded audio ships with the app.
enum IntroMusic {
    private static var engine: AVAudioEngine?
    private static var player: AVAudioPlayerNode?
    private static var playedThisLaunch = false

    /// Plays once per launch when the option is on.
    static func playAtLaunch(enabled: Bool) {
        guard enabled, !playedThisLaunch else { return }
        play()
    }

    /// The welcome plays it too, if the option is on and nothing has played yet.
    static func playAtWelcome(enabled: Bool) { playAtLaunch(enabled: enabled) }

    static func play() {
        playedThisLaunch = true
        stop()
        let sampleRate = 44_100.0
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2),
              let buffer = IntroTune.render(sampleRate: sampleRate, format: format) else { return }
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.5
        do { try engine.start() } catch { return }
        player.scheduleBuffer(buffer) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { if Self.player === player { stop() } }
        }
        player.play()
        Self.engine = engine
        Self.player = player
    }

    static func stop() {
        player?.stop()
        engine?.stop()
        player = nil
        engine = nil
    }
}

/// The notes of the tune and a small additive synth (a few sine partials with a soft attack and decay).
enum IntroTune {
    struct Note {
        let start: Double
        let length: Double
        let midi: Int
        let gain: Double
    }

    /// C major with an added sixth and ninth, rising, then resolving: original to Grabwell Typing Tutor.
    static let notes: [Note] = {
        var n: [Note] = []
        let run = [60, 64, 67, 69, 72, 74, 76]
        for (i, m) in run.enumerated() { n.append(Note(start: Double(i) * 0.14, length: 0.9, midi: m, gain: 0.30)) }
        for m in [48, 55, 64, 67, 72, 79] { n.append(Note(start: 1.05, length: 2.0, midi: m, gain: m < 60 ? 0.22 : 0.16)) }
        return n
    }()

    static var duration: Double { notes.map { $0.start + $0.length }.max() ?? 0 }

    static func frequency(midi: Int) -> Double { 440 * pow(2, Double(midi - 69) / 12) }

    static func render(sampleRate: Double, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount((duration + 0.1) * sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let left = buffer.floatChannelData?[0], let right = buffer.floatChannelData?[1] else { return nil }
        buffer.frameLength = frames
        for i in 0..<Int(frames) { left[i] = 0; right[i] = 0 }
        for (index, note) in notes.enumerated() {
            let f = frequency(midi: note.midi)
            let first = Int(note.start * sampleRate)
            let count = min(Int(note.length * sampleRate), Int(frames) - first)
            guard count > 0 else { continue }
            // Spread notes a little across the stereo field.
            let pan = 0.5 + 0.25 * sin(Double(index) * 1.7)
            for k in 0..<count {
                let t = Double(k) / sampleRate
                let attack = min(1, t / 0.012)
                let decay = exp(-t * 3.2 / note.length)
                let tail = min(1, (note.length - t) / 0.05)
                let wave = sin(2 * .pi * f * t) + 0.35 * sin(4 * .pi * f * t) * exp(-t * 6) + 0.12 * sin(6 * .pi * f * t) * exp(-t * 9)
                let v = Float(wave * note.gain * attack * decay * max(0, tail))
                left[first + k] += v * Float(1 - pan)
                right[first + k] += v * Float(pan)
            }
        }
        // Normalise the peak to 0.8 of full scale; the mixer volume keeps it soft.
        var peak: Float = 0
        for i in 0..<Int(frames) { peak = max(peak, abs(left[i]), abs(right[i])) }
        if peak > 0 {
            let g = 0.8 / peak
            for i in 0..<Int(frames) { left[i] *= g; right[i] *= g }
        }
        return buffer
    }
}
