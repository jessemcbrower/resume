import SwiftUI
import UIKit

struct PianoKeyboardView: UIViewRepresentable {
    var firstMidi: Int
    var keyCount: Int
    var showLabels: Bool
    var onNoteOn: (Int, Float) -> Void
    var onNoteOff: (Int) -> Void

    func makeUIView(context: Context) -> KeyboardUIView {
        let view = KeyboardUIView()
        view.onNoteOn = onNoteOn
        view.onNoteOff = onNoteOff
        view.configure(firstMidi: firstMidi, keyCount: keyCount, showLabels: showLabels)
        return view
    }

    func updateUIView(_ uiView: KeyboardUIView, context: Context) {
        uiView.onNoteOn = onNoteOn
        uiView.onNoteOff = onNoteOff
        uiView.configure(firstMidi: firstMidi, keyCount: keyCount, showLabels: showLabels)
    }
}

/// Draws the keys with CoreGraphics and handles raw multi-touch so chords and
/// glissando (sliding a finger across keys) work the way a real keyboard does.
final class KeyboardUIView: UIView {

    private struct Key {
        let midi: Int
        let isBlack: Bool
        var frame: CGRect = .zero
    }

    var onNoteOn: ((Int, Float) -> Void)?
    var onNoteOff: ((Int) -> Void)?

    private(set) var firstMidi = 48
    private(set) var keyCount = 25
    private var showLabels = true

    private var keys: [Key] = []
    private var touchNotes: [ObjectIdentifier: Int] = [:]
    private var pressCounts: [Int: Int] = [:]
    private let haptics = UIImpactFeedbackGenerator(style: .light)

    private let accent = UIColor(red: 0.58, green: 0.4, blue: 1.0, alpha: 1)
    private let accentDeep = UIColor(red: 0.35, green: 0.2, blue: 0.8, alpha: 1)

    override init(frame: CGRect) {
        super.init(frame: frame)
        isMultipleTouchEnabled = true
        backgroundColor = .clear
        contentMode = .redraw
        haptics.prepare()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(firstMidi: Int, keyCount: Int, showLabels: Bool) {
        if firstMidi != self.firstMidi || keyCount != self.keyCount {
            // The synth is silenced by the caller before shifting range; just
            // drop local touch state so stale notes can't stick.
            touchNotes.removeAll()
            pressCounts.removeAll()
            self.firstMidi = firstMidi
            self.keyCount = keyCount
            rebuildKeys()
        }
        self.showLabels = showLabels
        setNeedsLayout()
        setNeedsDisplay()
    }

    // MARK: - Layout

    private func rebuildKeys() {
        keys = (0..<keyCount).map {
            Key(midi: firstMidi + $0, isBlack: NoteUtils.isBlack(firstMidi + $0))
        }
        layoutKeys()
    }

    private func layoutKeys() {
        let whiteCount = keys.filter { !$0.isBlack }.count
        guard whiteCount > 0, bounds.width > 0, bounds.height > 0 else { return }
        let whiteWidth = bounds.width / CGFloat(whiteCount)
        let blackWidth = whiteWidth * 0.58
        let blackHeight = bounds.height * 0.62
        var whiteIndex = 0
        for i in keys.indices {
            if keys[i].isBlack {
                keys[i].frame = CGRect(
                    x: CGFloat(whiteIndex) * whiteWidth - blackWidth / 2,
                    y: 0, width: blackWidth, height: blackHeight
                )
            } else {
                keys[i].frame = CGRect(
                    x: CGFloat(whiteIndex) * whiteWidth,
                    y: 0, width: whiteWidth, height: bounds.height
                )
                whiteIndex += 1
            }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if keys.isEmpty { rebuildKeys() } else { layoutKeys() }
        setNeedsDisplay()
    }

    // MARK: - Drawing

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        for key in keys where !key.isBlack { drawWhiteKey(key, in: ctx) }
        for key in keys where key.isBlack { drawBlackKey(key, in: ctx) }
    }

    private func isPressed(_ key: Key) -> Bool {
        pressCounts[key.midi] != nil
    }

    private func drawWhiteKey(_ key: Key, in ctx: CGContext) {
        let rect = key.frame.insetBy(dx: 1, dy: 0)
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: [.bottomLeft, .bottomRight],
            cornerRadii: CGSize(width: 7, height: 7)
        )
        if isPressed(key) {
            fillGradient(ctx, path: path,
                         top: accent.withAlphaComponent(0.95),
                         bottom: accentDeep)
        } else {
            fillGradient(ctx, path: path,
                         top: UIColor(white: 0.99, alpha: 1),
                         bottom: UIColor(white: 0.86, alpha: 1))
        }
        UIColor(white: 0.1, alpha: 0.55).setStroke()
        path.lineWidth = 1
        path.stroke()

        if showLabels {
            let pc = ((key.midi % 12) + 12) % 12
            let isC = pc == 0
            let text = NoteUtils.name(key.midi) as NSString
            let color: UIColor = isPressed(key)
                ? UIColor(white: 1, alpha: 0.95)
                : (isC ? accentDeep : UIColor(white: 0.45, alpha: 0.8))
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 11, weight: isC ? .bold : .medium),
                .foregroundColor: color,
            ]
            let size = text.size(withAttributes: attributes)
            text.draw(
                at: CGPoint(x: rect.midX - size.width / 2, y: rect.maxY - size.height - 8),
                withAttributes: attributes
            )
        }
    }

    private func drawBlackKey(_ key: Key, in ctx: CGContext) {
        let rect = key.frame
        let path = UIBezierPath(
            roundedRect: rect,
            byRoundingCorners: [.bottomLeft, .bottomRight],
            cornerRadii: CGSize(width: 5, height: 5)
        )
        if isPressed(key) {
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: 12, color: accent.cgColor)
            accent.setFill()
            path.fill()
            ctx.restoreGState()
        } else {
            fillGradient(ctx, path: path,
                         top: UIColor(white: 0.12, alpha: 1),
                         bottom: UIColor(white: 0.26, alpha: 1))
        }
        UIColor.black.setStroke()
        path.lineWidth = 1
        path.stroke()

        // Glossy highlight along the top edge.
        let gloss = UIBezierPath(
            rect: CGRect(x: rect.minX + 2, y: rect.minY, width: rect.width - 4, height: 3)
        )
        UIColor(white: 1, alpha: isPressed(key) ? 0.5 : 0.16).setFill()
        gloss.fill()
    }

    private func fillGradient(_ ctx: CGContext, path: UIBezierPath, top: UIColor, bottom: UIColor) {
        guard let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [top.cgColor, bottom.cgColor] as CFArray,
            locations: [0, 1] as [CGFloat]
        ) else {
            top.setFill()
            path.fill()
            return
        }
        ctx.saveGState()
        path.addClip()
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: path.bounds.midX, y: path.bounds.minY),
            end: CGPoint(x: path.bounds.midX, y: path.bounds.maxY),
            options: []
        )
        ctx.restoreGState()
    }

    // MARK: - Touch handling

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let point = touch.location(in: self)
            guard let key = key(at: point) else { continue }
            press(key, touch: touch, at: point)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let point = touch.location(in: self)
            let id = ObjectIdentifier(touch)
            let newKey = key(at: point)
            let oldNote = touchNotes[id]
            guard newKey?.midi != oldNote else { continue }
            if let oldNote {
                touchNotes[id] = nil
                release(oldNote)
            }
            if let newKey {
                press(newKey, touch: touch, at: point)
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        endTouches(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        endTouches(touches)
    }

    private func endTouches(_ touches: Set<UITouch>) {
        for touch in touches {
            if let note = touchNotes.removeValue(forKey: ObjectIdentifier(touch)) {
                release(note)
            }
        }
    }

    private func press(_ key: Key, touch: UITouch, at point: CGPoint) {
        touchNotes[ObjectIdentifier(touch)] = key.midi
        let count = pressCounts[key.midi] ?? 0
        pressCounts[key.midi] = count + 1
        guard count == 0 else { return }
        // Striking lower on the key plays louder, like a velocity-sensitive pad.
        let relativeY = Float(point.y / max(1, key.frame.height))
        let velocity = min(1, max(0.35, 0.35 + relativeY * 0.65))
        onNoteOn?(key.midi, velocity)
        haptics.impactOccurred(intensity: 0.6)
        setNeedsDisplay()
    }

    private func release(_ midi: Int) {
        let count = pressCounts[midi] ?? 0
        if count <= 1 {
            pressCounts[midi] = nil
            onNoteOff?(midi)
            setNeedsDisplay()
        } else {
            pressCounts[midi] = count - 1
        }
    }

    private func key(at point: CGPoint) -> Key? {
        guard bounds.contains(point) else { return nil }
        if let black = keys.first(where: {
            $0.isBlack && $0.frame.insetBy(dx: -3, dy: 0).contains(point)
        }) {
            return black
        }
        return keys.first(where: { !$0.isBlack && $0.frame.contains(point) })
    }
}
