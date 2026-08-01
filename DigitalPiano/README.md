# Digital Piano 🎹

A polyphonic digital piano for iPhone and iPad, built with SwiftUI, UIKit, and
a custom additive synthesizer on `AVAudioEngine`. No samples, no dependencies —
every note is synthesized in real time.

## Features

- **25 keys (2 full octaves, C to C)** with octave shift covering C1–C7
- **Real multi-touch**: play chords with all ten fingers, slide for glissando
- **5 instruments**: Grand Piano, E-Piano, Organ, Synth Strings, and 8-Bit —
  each an additive-synthesis patch with its own harmonics, envelope, and vibrato
- **Velocity sensitivity**: strike lower on a key to play louder
- **Sustain pedal** and an adjustable **reverb** (AVAudioUnitReverb, medium hall)
- **Live chord detection**: hold a chord and its name (C, Am7, G7, Fsus4…)
  appears above the keyboard
- **Note labels**, haptic feedback on every key press, dark glassy UI

## Building & running (2 minutes)

You need a Mac with Xcode 15 or newer.

1. Pull this branch and open `DigitalPiano/DigitalPiano.xcodeproj` in Xcode.
2. If your Apple ID isn't in Xcode yet: **Xcode → Settings → Accounts → “+”**
   and sign in with your Apple developer account.
3. Select the **DigitalPiano** target → **Signing & Capabilities** tab →
   set **Team** to your account. Xcode handles the rest automatically
   (signing style is already set to Automatic).
4. Plug in your iPhone (or pick a Simulator), choose it in the device picker
   next to the scheme, and press **⌘R**.

First run on a physical device: if iOS blocks the app, go to
**Settings → General → VPN & Device Management** on the phone and trust your
developer certificate. With a free Apple account the app expires after 7 days
(just hit ⌘R again); with a paid developer account it lasts a year.

The app is landscape-only — rotate your phone and play.

## How the sound works

`PianoSynth` renders audio sample-by-sample inside an `AVAudioSourceNode`
callback. Each of up to 24 simultaneous voices sums a bank of sine harmonics.
Percussive patches (Grand, E-Piano) use an exponentially decaying envelope
whose upper harmonics fade faster than the fundamental — the same thing that
makes a real piano note mellow as it rings — and higher notes decay faster,
like shorter strings. Sustained patches (Organ, Strings, 8-Bit) hold while a
key is down. The mix runs through a `tanh` soft clipper (so big chords saturate
gracefully instead of clipping) and a reverb unit.

The keyboard itself is a UIKit view (`KeyboardUIView`) because SwiftUI's
gesture system can't track independent simultaneous touches; raw
`touchesBegan/Moved/Ended` handling is what makes chords and glissando feel
right.
