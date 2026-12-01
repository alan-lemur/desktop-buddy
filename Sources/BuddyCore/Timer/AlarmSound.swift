import Foundation

/// Alarm sounds, synthesized from scratch (no audio files, nothing to license).
/// `render` produces one loop of the sound; players repeat it until dismissed.
/// The web version uses the same formulas, so both sound the same.
public enum AlarmSound: String, CaseIterable, Sendable {
    case chimes, bell, beeps, marimba, birds

    public var displayName: String {
        switch self {
        case .chimes: return "Chimes"
        case .bell: return "Ringing Bell"
        case .beeps: return "Beep Beep"
        case .marimba: return "Marimba"
        case .birds: return "Birdsong"
        }
    }

    /// Length of one loop, in seconds.
    public var loopLength: Double {
        switch self {
        case .chimes: return 2.0
        case .bell: return 1.7
        case .beeps: return 1.25
        case .marimba: return 1.6
        case .birds: return 2.2
        }
    }

    /// One loop of mono samples in -1...1, peak-normalized to 0.6.
    public func render(sampleRate sr: Double = 44_100) -> [Float] {
        let n = Int(loopLength * sr)
        var out = [Float](repeating: 0, count: n)
        let tau = 2 * Double.pi

        /// Adds a struck tone: partials (ratio, gain) with exponential decay and a 4 ms attack.
        func strike(at t0: Double, _ f: Double, _ partials: [(Double, Double)], decay: Double, length: Double, gain: Double = 1) {
            let a = Int(t0 * sr), len = Int(length * sr)
            for i in 0..<len where a + i < n {
                let t = Double(i) / sr
                let env = min(1, t / 0.004) * exp(-t * decay)
                var v = 0.0
                for (k, (r, g)) in partials.enumerated() { v += g * sin(tau * f * r * t) * exp(-t * decay * Double(k) * 0.6) }
                out[a + i] += Float(v * env * gain)
            }
        }

        switch self {
        case .chimes:
            // A falling three-note door-chime figure, bell-like (inharmonic partials).
            for (j, f) in [1318.5, 1046.5, 784.0].enumerated() {
                strike(at: Double(j) * 0.36, f, [(1, 1), (2.76, 0.35), (5.4, 0.12)], decay: 2.6, length: 1.25)
            }
        case .bell:
            // A wind-up alarm clock: a hammer striking a small bell ~18 times a second, then a breath.
            var t = 0.0
            while t < 1.15 {
                strike(at: t, 1480, [(1, 1), (1.52, 0.5), (2.71, 0.25)], decay: 9, length: 0.25, gain: 0.55)
                t += 1.0 / 18
            }
        case .beeps:
            // Classic digital watch: four short beeps, then a pause.
            for j in 0..<4 {
                let a = Int((Double(j) * 0.16) * sr), len = Int(0.09 * sr)
                for i in 0..<len where a + i < n {
                    let t = Double(i) / sr
                    let env = min(1, t / 0.005) * min(1, (0.09 - t) / 0.005)
                    out[a + i] += Float(env * (sin(tau * 2000 * t) + 0.18 * sin(tau * 6000 * t)) * 0.7)
                }
            }
        case .marimba:
            // A cheerful rising arpeggio.
            let notes = [523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5]
            for (j, f) in notes.enumerated() {
                strike(at: Double(j) * 0.14, f, [(1, 1), (3.93, 0.3), (9.2, 0.08)], decay: 5.5, length: 0.7)
            }
        case .birds:
            // Three upward chirps and a little trill.
            for j in 0..<3 {
                let a = Int((Double(j) * 0.22) * sr), len = Int(0.12 * sr)
                var ph = 0.0
                for i in 0..<len where a + i < n {
                    let t = Double(i) / sr, u = t / 0.12
                    let f = 2600 + 1700 * u * u + 120 * sin(tau * 38 * t)
                    ph += tau * f / sr
                    out[a + i] += Float(sin(ph) * sin(.pi * u) * 0.8)
                }
            }
            let a = Int(0.85 * sr), len = Int(0.5 * sr)
            var ph = 0.0
            for i in 0..<len where a + i < n {
                let t = Double(i) / sr, u = t / 0.5
                let f = 3400 - 600 * u + 400 * sin(tau * 22 * t)
                ph += tau * f / sr
                out[a + i] += Float(sin(ph) * sin(.pi * u) * (0.5 + 0.5 * sin(tau * 22 * t)) * 0.6)
            }
        }

        let peak = out.reduce(Float(0)) { max($0, abs($1)) }
        if peak > 0 { let g = 0.6 / peak; for i in out.indices { out[i] *= g } }
        return out
    }

    /// A 16-bit mono WAV file of one loop (what the Mac player uses).
    public func wavData(sampleRate: Int = 44_100) -> Data {
        let samples = render(sampleRate: Double(sampleRate))
        var d = Data()
        func u32(_ v: UInt32) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        func u16(_ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        let bytes = UInt32(samples.count * 2)
        d.append(contentsOf: Array("RIFF".utf8)); u32(36 + bytes); d.append(contentsOf: Array("WAVE".utf8))
        d.append(contentsOf: Array("fmt ".utf8)); u32(16); u16(1); u16(1); u32(UInt32(sampleRate)); u32(UInt32(sampleRate * 2)); u16(2); u16(16)
        d.append(contentsOf: Array("data".utf8)); u32(bytes)
        for s in samples { u16(UInt16(bitPattern: Int16(clamp(Double(s), -1, 1) * 32_767))) }
        return d
    }
}
