import Foundation
import Testing
@testable import BuddyCore

private let sr = 48000.0

private func feed(_ a: AudioAnalyzer, _ gen: (Int) -> Float, seconds: Double) {
    let n = Int(seconds * sr)
    var buf = [Float](repeating: 0, count: 1024)
    var i = 0
    while i < n {
        let k = min(1024, n - i)
        for j in 0..<k { buf[j] = gen(i + j) }
        buf.withUnsafeBufferPointer { a.process(mono: UnsafeBufferPointer(rebasing: $0[0..<k]), sampleRate: sr) }
        i += k
    }
}

/// Kick drum + hats + bass at a given tempo.
private func beat(bpm: Double) -> (Int) -> Float {
    var seed: UInt32 = 7
    return { i in
        let t = Double(i) / sr
        let period = 60 / bpm
        let tb = t.truncatingRemainder(dividingBy: period)
        let kick = sin(2 * .pi * (55 + 90 * exp(-tb * 30)) * tb) * exp(-tb * 10)
        seed = seed &* 1_664_525 &+ 1_013_904_223
        let noise = Double(Int32(bitPattern: seed)) / Double(Int32.max)
        let half = t.truncatingRemainder(dividingBy: period / 2)
        let hat = 0.1 * noise * exp(-half * 70)
        let bass = 0.2 * sin(2 * .pi * 110 * t)
        return Float(0.5 * (kick + hat + bass))
    }
}

@Test func detectsMusicAndTempo() {
    let a = AudioAnalyzer()
    feed(a, beat(bpm: 120), seconds: 14)
    #expect(a.scene.kind == .music)
    #expect(abs(a.scene.bpm - 120) < 3)
    #expect(a.scene.beatConfidence > 0.5)
}

@Test func detectsSlowTempo() {
    let a = AudioAnalyzer()
    feed(a, beat(bpm: 80), seconds: 16)
    #expect(a.scene.kind == .music)
    // 80 BPM or its double is acceptable; the engine folds tempi anyway.
    let b = a.scene.bpm
    #expect(abs(b - 80) < 3 || abs(b - 160) < 5)
}

@Test func steadyNoiseIsNotMusic() {
    let a = AudioAnalyzer()
    var seed: UInt32 = 3
    feed(a, { _ in
        seed = seed &* 1_664_525 &+ 1_013_904_223
        return Float(Double(Int32(bitPattern: seed)) / Double(Int32.max)) * 0.3
    }, seconds: 20)
    #expect(a.scene.kind != .music)
    #expect(a.scene.kind != .silence)
}

@Test func silenceIsSilence() {
    let a = AudioAnalyzer()
    feed(a, { _ in 0 }, seconds: 5)
    #expect(a.scene.kind == .silence)
    #expect(a.scene.level < 0.05)
}

@Test func syllabicToneBurstsLookLikeSpeech() {
    // Crude speech stand-in: voiced harmonics at irregular syllable rate with pauses.
    let a = AudioAnalyzer()
    feed(a, { i in
        let t = Double(i) / sr
        let syll = max(0, sin(2 * .pi * 4.3 * t + 2 * sin(2 * .pi * 0.7 * t)))
        let phrase = sin(2 * .pi * 0.23 * t) > -0.4 ? 1.0 : 0.0
        let f0 = 140 + 30 * sin(2 * .pi * 0.9 * t)
        var v = 0.0
        for h in 1...12 where Double(h) * f0 < 3500 { v += sin(2 * .pi * f0 * Double(h) * t) / Double(h) }
        return Float(0.3 * v * syll * phrase)
    }, seconds: 15)
    #expect(a.scene.kind != .music)
    #expect(a.scene.speechConfidence > 0.4)
}
