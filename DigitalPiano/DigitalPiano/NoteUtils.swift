import Foundation

enum NoteUtils {
    static let names = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]

    static func isBlack(_ midi: Int) -> Bool {
        let pc = ((midi % 12) + 12) % 12
        return pc == 1 || pc == 3 || pc == 6 || pc == 8 || pc == 10
    }

    static func name(_ midi: Int) -> String {
        let pc = ((midi % 12) + 12) % 12
        return names[pc] + String(midi / 12 - 1)
    }

    static func frequency(_ midi: Int) -> Float {
        440 * powf(2, Float(midi - 69) / 12)
    }
}

enum ChordDetector {
    private static let patterns: [(suffix: String, pcs: Set<Int>)] = [
        ("", [0, 4, 7]),
        ("m", [0, 3, 7]),
        ("dim", [0, 3, 6]),
        ("aug", [0, 4, 8]),
        ("sus2", [0, 2, 7]),
        ("sus4", [0, 5, 7]),
        ("7", [0, 4, 7, 10]),
        ("maj7", [0, 4, 7, 11]),
        ("m7", [0, 3, 7, 10]),
        ("dim7", [0, 3, 6, 9]),
        ("6", [0, 4, 7, 9]),
        ("m6", [0, 3, 7, 9]),
    ]

    /// Names the chord formed by the held notes, preferring the lowest
    /// sounding note as root so inversions still read naturally.
    static func name(for notes: Set<Int>) -> String? {
        guard notes.count >= 3 else { return nil }
        let sorted = notes.sorted()
        let pcs = Set(sorted.map { (($0 % 12) + 12) % 12 })
        var rootCandidates: [Int] = []
        for midi in sorted {
            let pc = ((midi % 12) + 12) % 12
            if !rootCandidates.contains(pc) { rootCandidates.append(pc) }
        }
        for root in rootCandidates {
            let relative = Set(pcs.map { (($0 - root) + 12) % 12 })
            for pattern in patterns where relative == pattern.pcs {
                return NoteUtils.names[root] + pattern.suffix
            }
        }
        return nil
    }
}
