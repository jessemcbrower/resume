import SwiftUI

struct ContentView: View {
    @StateObject private var synth = PianoSynth()
    @State private var octaveBase = 48  // C3
    @State private var showLabels = true
    @State private var activeNotes: Set<Int> = []

    private let keyCount = 25  // C to C, two full octaves

    private var titleGradient: LinearGradient {
        LinearGradient(
            colors: [Color(red: 0.7, green: 0.5, blue: 1), Color(red: 0.4, green: 0.75, blue: 1)],
            startPoint: .leading, endPoint: .trailing
        )
    }

    var body: some View {
        VStack(spacing: 8) {
            controlBar
            noteReadout
            keyboard
        }
        .padding(.top, 10)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.05, green: 0.04, blue: 0.11),
                    Color(red: 0.14, green: 0.07, blue: 0.24),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
        )
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .bottom)
    }

    // MARK: - Controls

    private var controlBar: some View {
        HStack(spacing: 12) {
            Text("Digital Piano")
                .font(.headline.weight(.bold))
                .foregroundStyle(titleGradient)
                .fixedSize()

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Instrument.all) { instrument in
                        instrumentButton(instrument)
                    }
                }
            }

            octaveControls

            toggleButton(
                symbol: "infinity",
                label: "Sustain",
                isOn: synth.sustainOn
            ) {
                synth.setSustain(!synth.sustainOn)
            }

            toggleButton(
                symbol: "textformat",
                label: "Labels",
                isOn: showLabels
            ) {
                showLabels.toggle()
            }

            HStack(spacing: 6) {
                Image(systemName: "water.waves")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.6))
                Slider(value: $synth.reverbMix, in: 0...80)
                    .frame(width: 100)
                    .tint(Color(red: 0.58, green: 0.4, blue: 1))
            }
        }
        .padding(.horizontal, 14)
    }

    private func instrumentButton(_ instrument: Instrument) -> some View {
        let selected = synth.instrumentIndex == instrument.id
        return Button {
            synth.instrumentIndex = instrument.id
        } label: {
            Label(instrument.name, systemImage: instrument.symbol)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    selected
                        ? AnyShapeStyle(
                            LinearGradient(
                                colors: [Color(red: 0.55, green: 0.35, blue: 1), Color(red: 0.3, green: 0.5, blue: 1)],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            )
                        )
                        : AnyShapeStyle(Color.white.opacity(0.08)),
                    in: Capsule()
                )
                .foregroundColor(selected ? .white : .white.opacity(0.7))
        }
        .buttonStyle(.plain)
    }

    private var octaveControls: some View {
        HStack(spacing: 4) {
            Button {
                shiftOctave(by: -12)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .font(.title3)
                    .foregroundColor(.white.opacity(octaveBase > 24 ? 0.85 : 0.25))
            }
            .buttonStyle(.plain)
            .disabled(octaveBase <= 24)

            Text("\(NoteUtils.name(octaveBase))–\(NoteUtils.name(octaveBase + keyCount - 1))")
                .font(.caption.monospaced().weight(.semibold))
                .foregroundColor(.white.opacity(0.8))
                .frame(width: 64)

            Button {
                shiftOctave(by: 12)
            } label: {
                Image(systemName: "plus.circle.fill")
                    .font(.title3)
                    .foregroundColor(.white.opacity(octaveBase < 72 ? 0.85 : 0.25))
            }
            .buttonStyle(.plain)
            .disabled(octaveBase >= 72)
        }
    }

    private func toggleButton(symbol: String, label: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(label, systemImage: symbol)
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    isOn ? Color(red: 0.55, green: 0.35, blue: 1).opacity(0.75) : Color.white.opacity(0.08),
                    in: Capsule()
                )
                .foregroundColor(isOn ? .white : .white.opacity(0.6))
        }
        .buttonStyle(.plain)
    }

    private func shiftOctave(by amount: Int) {
        synth.allNotesOff()
        activeNotes.removeAll()
        octaveBase = min(72, max(24, octaveBase + amount))
    }

    // MARK: - Note readout

    private var noteReadout: some View {
        HStack(spacing: 6) {
            if let chord = ChordDetector.name(for: activeNotes) {
                Text(chord)
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(titleGradient)
                    .padding(.trailing, 4)
            }
            ForEach(activeNotes.sorted(), id: \.self) { midi in
                Text(NoteUtils.name(midi))
                    .font(.caption2.monospaced().weight(.semibold))
                    .foregroundColor(.white.opacity(0.9))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color(red: 0.55, green: 0.35, blue: 1).opacity(0.35), in: Capsule())
            }
            if activeNotes.isEmpty {
                Text("Play something ✨")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.3))
            }
        }
        .frame(height: 24)
        .animation(.easeOut(duration: 0.12), value: activeNotes)
    }

    // MARK: - Keyboard

    private var keyboard: some View {
        PianoKeyboardView(
            firstMidi: octaveBase,
            keyCount: keyCount,
            showLabels: showLabels,
            onNoteOn: { midi, velocity in
                synth.noteOn(midi: midi, velocity: velocity)
                activeNotes.insert(midi)
            },
            onNoteOff: { midi in
                synth.noteOff(midi: midi)
                activeNotes.remove(midi)
            }
        )
        .padding(.horizontal, 8)
        .ignoresSafeArea(edges: .bottom)
    }
}

#Preview {
    ContentView()
}
