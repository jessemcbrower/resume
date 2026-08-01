import AVFoundation
import UIKit

/// Polyphonic additive synthesizer. Notes are rendered sample-by-sample in an
/// AVAudioSourceNode callback: each voice sums a bank of sine harmonics whose
/// upper partials fade over time (so piano tones mellow as they ring), shaped
/// by an ADSR-style envelope, then the mix runs through a soft clipper and a
/// reverb unit.
final class PianoSynth: ObservableObject {

    static let maxVoices = 24

    private struct Voice {
        var active = false
        var midi = 0
        var frequency: Float = 440
        var theta: Float = 0
        var lfoPhase: Float = 0
        var env: Float = 0
        /// 0 = attack, 1 = decay/sustain, 2 = release
        var stage = 0
        var held = false
        var sustained = false
        var age: UInt64 = 0
        var instrument = 0
        var amplitude: Float = 0
        var attackStep: Float = 0
        var decayCoef: Float = 0
        var sustainLevel: Float = 0
        var releaseCoef: Float = 0
        var brightness: Float = 1
        var brightnessCoef: Float = 1
        var vibratoRate: Float = 0
        var vibratoDepth: Float = 0
        var maxHarmonics = 1
    }

    @Published var instrumentIndex = 0
    @Published private(set) var sustainOn = false
    @Published var reverbMix: Float = 25 {
        didSet { reverb.wetDryMix = reverbMix }
    }

    private let engine = AVAudioEngine()
    private let reverb = AVAudioUnitReverb()
    private var sourceNode: AVAudioSourceNode!
    private let lock = NSLock()
    private var voices = [Voice](repeating: Voice(), count: PianoSynth.maxVoices)
    private var voiceClock: UInt64 = 0
    private var sampleRate: Float = 44100
    private let masterGain: Float = 0.85
    private var observers: [NSObjectProtocol] = []

    init() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
        if session.sampleRate > 0 {
            sampleRate = Float(session.sampleRate)
        }

        let format = AVAudioFormat(standardFormatWithSampleRate: Double(sampleRate), channels: 1)!
        sourceNode = AVAudioSourceNode(format: format) { [weak self] isSilence, _, frameCount, audioBufferList -> OSStatus in
            guard let self else {
                isSilence.pointee = true
                return noErr
            }
            return self.render(frameCount: frameCount, audioBufferList: audioBufferList)
        }

        engine.attach(sourceNode)
        engine.attach(reverb)
        engine.connect(sourceNode, to: reverb, format: format)
        engine.connect(reverb, to: engine.mainMixerNode, format: nil)
        reverb.loadFactoryPreset(.mediumHall)
        reverb.wetDryMix = reverbMix
        engine.mainMixerNode.outputVolume = 0.9
        startEngine()

        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let info = note.userInfo,
                  let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw)
            else { return }
            if type == .ended { self?.startEngine() }
        })
        observers.append(center.addObserver(
            forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            self?.startEngine()
        })
    }

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        engine.stop()
    }

    private func startEngine() {
        try? AVAudioSession.sharedInstance().setActive(true)
        if !engine.isRunning {
            try? engine.start()
        }
    }

    // MARK: - Playing

    func noteOn(midi: Int, velocity: Float) {
        let patch = Instrument.all[instrumentIndex].patch
        let freq = NoteUtils.frequency(midi)

        var voice = Voice()
        voice.active = true
        voice.midi = midi
        voice.frequency = freq
        voice.instrument = instrumentIndex
        voice.held = true
        voice.amplitude = patch.gain * (0.35 + 0.65 * min(1, max(0, velocity)))
        voice.attackStep = 1 / max(1, patch.attackSeconds * sampleRate)
        var decayRate = patch.decayPerSecond
        if patch.sustainLevel == 0 {
            // Percussive patches: higher notes die away faster, like real strings.
            decayRate *= max(0.6, 1 + Float(midi - 48) / 30)
        }
        voice.decayCoef = expf(-decayRate / sampleRate)
        voice.sustainLevel = patch.sustainLevel
        voice.releaseCoef = expf(-1 / (max(0.005, patch.releaseSeconds) * sampleRate))
        voice.brightnessCoef = expf(-patch.brightnessDecayPerSecond / sampleRate)
        voice.vibratoRate = patch.vibratoRate
        voice.vibratoDepth = patch.vibratoDepth
        voice.maxHarmonics = max(1, min(patch.harmonics.count, Int(sampleRate * 0.45 / freq)))

        lock.lock()
        voiceClock += 1
        voice.age = voiceClock
        var index = voices.firstIndex(where: { !$0.active })
        if index == nil {
            index = voices.indices.min(by: { voices[$0].age < voices[$1].age })
        }
        if let index {
            voices[index] = voice
        }
        lock.unlock()
    }

    func noteOff(midi: Int) {
        lock.lock()
        for i in voices.indices where voices[i].active && voices[i].midi == midi && voices[i].held {
            voices[i].held = false
            if sustainOn {
                voices[i].sustained = true
            } else {
                voices[i].stage = 2
            }
        }
        lock.unlock()
    }

    func setSustain(_ on: Bool) {
        sustainOn = on
        guard !on else { return }
        lock.lock()
        for i in voices.indices where voices[i].active && voices[i].sustained && !voices[i].held {
            voices[i].sustained = false
            voices[i].stage = 2
        }
        lock.unlock()
    }

    func allNotesOff() {
        lock.lock()
        for i in voices.indices where voices[i].active {
            voices[i].held = false
            voices[i].sustained = false
            voices[i].stage = 2
        }
        lock.unlock()
    }

    // MARK: - Rendering

    private func render(frameCount: AVAudioFrameCount, audioBufferList: UnsafeMutablePointer<AudioBufferList>) -> OSStatus {
        let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
        let frames = Int(frameCount)
        guard abl.count > 0, let firstData = abl[0].mData else { return noErr }
        let out = firstData.assumingMemoryBound(to: Float.self)
        out.update(repeating: 0, count: frames)

        lock.lock()
        for i in voices.indices where voices[i].active {
            renderVoice(&voices[i], into: out, frames: frames)
        }
        lock.unlock()

        for i in 0..<frames {
            out[i] = tanhf(out[i] * 0.7) * masterGain
        }
        if abl.count > 1 {
            for j in 1..<abl.count {
                if let dst = abl[j].mData?.assumingMemoryBound(to: Float.self) {
                    dst.update(from: out, count: frames)
                }
            }
        }
        return noErr
    }

    private func renderVoice(_ voice: inout Voice, into out: UnsafeMutablePointer<Float>, frames: Int) {
        let harmonics = Instrument.all[voice.instrument].patch.harmonics
        let harmonicCount = min(harmonics.count, voice.maxHarmonics)
        let twoPi = 2 * Float.pi
        let baseIncrement = twoPi * voice.frequency / sampleRate
        let lfoIncrement = twoPi * voice.vibratoRate / sampleRate

        var theta = voice.theta
        var env = voice.env
        var brightness = voice.brightness
        var lfoPhase = voice.lfoPhase

        frameLoop: for i in 0..<frames {
            switch voice.stage {
            case 0:
                env += voice.attackStep
                if env >= 1 {
                    env = 1
                    voice.stage = 1
                }
            case 1:
                env = voice.sustainLevel + (env - voice.sustainLevel) * voice.decayCoef
                if voice.sustainLevel == 0 && env < 0.0004 {
                    voice.active = false
                }
            default:
                env *= voice.releaseCoef
                if env < 0.0004 {
                    voice.active = false
                }
            }
            if !voice.active { break frameLoop }

            brightness *= voice.brightnessCoef

            var increment = baseIncrement
            if voice.vibratoDepth > 0 {
                lfoPhase += lfoIncrement
                if lfoPhase > twoPi { lfoPhase -= twoPi }
                increment = baseIncrement * (1 + voice.vibratoDepth * sinf(lfoPhase))
            }
            theta += increment
            if theta > twoPi { theta -= twoPi }

            var sample: Float = 0
            var harmonicBrightness: Float = 1
            for h in 0..<harmonicCount {
                let amp = harmonics[h]
                if amp > 0 {
                    sample += amp * sinf(Float(h + 1) * theta) * harmonicBrightness
                }
                harmonicBrightness *= brightness
            }
            out[i] += sample * env * voice.amplitude
        }

        voice.theta = theta
        voice.env = env
        voice.brightness = brightness
        voice.lfoPhase = lfoPhase
    }
}
