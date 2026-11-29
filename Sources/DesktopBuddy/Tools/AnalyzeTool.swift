import AVFoundation
import BuddyCore

/// `--analyze <audio file>`: runs the analyzer over a file and prints a timeline.
/// Used to tune and verify music / speech detection without live capture.
enum AnalyzeTool {
    static func run(_ args: [String]) -> Int32 {
        guard let i = args.firstIndex(of: "--analyze"), i + 1 < args.count else { return 2 }
        let url = URL(fileURLWithPath: args[i + 1])
        guard let file = try? AVAudioFile(forReading: url) else {
            print("cannot open \(url.path)")
            return 1
        }
        let format = AVAudioFormat(standardFormatWithSampleRate: file.processingFormat.sampleRate,
                                   channels: file.processingFormat.channelCount)!
        let analyzer = AudioAnalyzer()
        var lastPrinted = -1.0
        analyzer.onScene = { s in
            guard s.time - lastPrinted >= 1 else { return }
            lastPrinted = s.time
            print(String(format: "t=%5.1fs %-7@ music=%.2f speech=%.2f rhythm=%.2f bpm=%5.1f energy=%.2f level=%.2f program=%3.0fs",
                         s.time, s.kind.rawValue as NSString, s.musicConfidence, s.speechConfidence,
                         s.rhythmicity, s.bpm, s.energy, s.level, s.programSeconds))
        }
        let chunk: AVAudioFrameCount = 1024
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunk)!
        var mono = [Float](repeating: 0, count: Int(chunk))
        while file.framePosition < file.length {
            do { try file.read(into: buffer, frameCount: chunk) } catch { break }
            let frames = Int(buffer.frameLength)
            let channels = Int(format.channelCount)
            guard frames > 0, let data = buffer.floatChannelData else { break }
            for f in 0..<frames {
                var sum: Float = 0
                for c in 0..<channels { sum += data[c][f] }
                mono[f] = sum / Float(channels)
            }
            mono.withUnsafeBufferPointer {
                analyzer.process(mono: UnsafeBufferPointer(rebasing: $0[0..<frames]), sampleRate: format.sampleRate)
            }
        }
        return 0
    }
}
