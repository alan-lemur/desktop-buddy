import Foundation

public enum AudioKind: String, Sendable {
    case silence, music, speech, other
}

/// A compact, privacy-safe summary of what the computer is playing. This is the
/// only thing that leaves the audio analyzer: no samples, no transcripts.
public struct AudioScene: Sendable, Equatable {
    public var level = 0.0               // 0...1 loudness
    public var kind: AudioKind = .silence
    public var musicConfidence = 0.0     // 0...1
    public var speechConfidence = 0.0    // 0...1
    public var rhythmicity = 0.0         // 0...1 periodicity of onsets
    public var bpm = 0.0
    public var beatConfidence = 0.0      // 0...1
    public var beatPhase = 0.0           // fractional beat position at `time`
    public var time = 0.0                // analyzer clock (seconds of audio processed)
    public var wallTime = 0.0            // host clock when this snapshot was published
    public var energy = 0.0              // 0...1 how energetic the music is
    public var programSeconds = 0.0      // how long continuous non-music program audio has been playing
    public var excitement = 0.0          // 0...1 recent sudden loudness jump
    public init() {}
    public static let silent = AudioScene()
}
