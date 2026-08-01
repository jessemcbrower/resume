import Foundation

/// Parameters that drive the additive synth for one instrument.
struct InstrumentPatch {
    /// Relative amplitude of each harmonic, starting at the fundamental.
    let harmonics: [Float]
    let attackSeconds: Float
    /// Exponential rate (per second) at which the envelope falls toward `sustainLevel`.
    let decayPerSecond: Float
    /// 0 = percussive (piano-like natural decay), 1 = holds while the key is down.
    let sustainLevel: Float
    let releaseSeconds: Float
    /// How quickly upper harmonics fade relative to the fundamental (0 = never).
    let brightnessDecayPerSecond: Float
    let vibratoRate: Float
    let vibratoDepth: Float
    let gain: Float
}

struct Instrument: Identifiable {
    let id: Int
    let name: String
    let symbol: String
    let patch: InstrumentPatch

    static let all: [Instrument] = [
        Instrument(
            id: 0, name: "Grand", symbol: "pianokeys",
            patch: InstrumentPatch(
                harmonics: [1.0, 0.5, 0.33, 0.2, 0.14, 0.09, 0.06, 0.04],
                attackSeconds: 0.002,
                decayPerSecond: 1.1,
                sustainLevel: 0,
                releaseSeconds: 0.15,
                brightnessDecayPerSecond: 1.8,
                vibratoRate: 0, vibratoDepth: 0,
                gain: 0.9
            )
        ),
        Instrument(
            id: 1, name: "E-Piano", symbol: "pianokeys.inverse",
            patch: InstrumentPatch(
                harmonics: [1.0, 0.02, 0.3, 0.01, 0.08, 0.0, 0.02],
                attackSeconds: 0.001,
                decayPerSecond: 1.4,
                sustainLevel: 0,
                releaseSeconds: 0.12,
                brightnessDecayPerSecond: 2.5,
                vibratoRate: 0, vibratoDepth: 0,
                gain: 1.0
            )
        ),
        Instrument(
            id: 2, name: "Organ", symbol: "building.columns",
            patch: InstrumentPatch(
                harmonics: [0.9, 1.0, 0.5, 0.6, 0.3, 0.2, 0.1, 0.15],
                attackSeconds: 0.004,
                decayPerSecond: 3,
                sustainLevel: 1.0,
                releaseSeconds: 0.05,
                brightnessDecayPerSecond: 0,
                vibratoRate: 6, vibratoDepth: 0.004,
                gain: 0.5
            )
        ),
        Instrument(
            id: 3, name: "Strings", symbol: "waveform",
            patch: InstrumentPatch(
                harmonics: [1.0, 0.5, 0.33, 0.25, 0.2, 0.17, 0.14, 0.12, 0.11, 0.1],
                attackSeconds: 0.3,
                decayPerSecond: 1.2,
                sustainLevel: 0.85,
                releaseSeconds: 0.5,
                brightnessDecayPerSecond: 0.4,
                vibratoRate: 5, vibratoDepth: 0.006,
                gain: 0.45
            )
        ),
        Instrument(
            id: 4, name: "8-Bit", symbol: "gamecontroller",
            patch: InstrumentPatch(
                harmonics: [1.0, 0, 0.33, 0, 0.2, 0, 0.14, 0, 0.11],
                attackSeconds: 0.001,
                decayPerSecond: 2,
                sustainLevel: 1.0,
                releaseSeconds: 0.03,
                brightnessDecayPerSecond: 0,
                vibratoRate: 0, vibratoDepth: 0,
                gain: 0.5
            )
        ),
    ]
}
