import AudioToolbox
import CoreAudio
import Foundation

enum TapError: Error, CustomStringConvertible {
    case os(String, OSStatus)
    var description: String {
        switch self { case let .os(what, status): return "\(what) failed (\(status))" }
    }
}

/// Captures what the Mac is playing using a Core Audio *process tap* (macOS 14.2+).
///
/// Why this API: it needs only the narrow "System Audio Recording" permission
/// (no microphone, no Screen Recording), it is output-only, and the tap is
/// private to this process. Samples are downmixed to mono and handed straight to
/// the analyzer; nothing is buffered beyond one callback or written anywhere.
@available(macOS 14.2, *)
final class SystemAudioTap {
    typealias Handler = (UnsafeBufferPointer<Float>, Double) -> Void

    private let queue: DispatchQueue
    private let handler: Handler
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private var mono = [Float](repeating: 0, count: 8192)
    private var sampleRate = 48000.0
    private(set) var isRunning = false

    init(queue: DispatchQueue, handler: @escaping Handler) {
        self.queue = queue
        self.handler = handler
    }

    deinit { stop() }

    func start() throws {
        guard !isRunning else { return }
        do {
            try startUnchecked()
            isRunning = true
        } catch {
            stop()
            throw error
        }
    }

    private func startUnchecked() throws {
        let desc = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
        desc.uuid = UUID()
        desc.muteBehavior = .unmuted
        desc.isPrivate = true
        desc.name = "Desktop Buddy listener"

        var err = AudioHardwareCreateProcessTap(desc, &tapID)
        guard err == noErr else { throw TapError.os("Creating the system audio tap", err) }

        var asbd = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioTapPropertyFormat,
                                              mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        err = AudioObjectGetPropertyData(tapID, &addr, 0, nil, &size, &asbd)
        guard err == noErr else { throw TapError.os("Reading the tap format", err) }
        sampleRate = asbd.mSampleRate > 0 ? asbd.mSampleRate : 48000

        let outputUID = try Self.defaultOutputDeviceUID()
        let description: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Desktop Buddy Tap",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: outputUID]],
            kAudioAggregateDeviceTapListKey: [[kAudioSubTapDriftCompensationKey: true,
                                               kAudioSubTapUIDKey: desc.uuid.uuidString]],
        ]
        err = AudioHardwareCreateAggregateDevice(description as CFDictionary, &aggregateID)
        guard err == noErr else { throw TapError.os("Creating the private aggregate device", err) }

        err = AudioDeviceCreateIOProcIDWithBlock(&procID, aggregateID, queue) { [weak self] _, input, _, _, _ in
            self?.consume(input)
        }
        guard err == noErr else { throw TapError.os("Registering the audio callback", err) }
        err = AudioDeviceStart(aggregateID, procID)
        guard err == noErr else { throw TapError.os("Starting audio capture", err) }
    }

    func stop() {
        if aggregateID != kAudioObjectUnknown {
            if let procID {
                AudioDeviceStop(aggregateID, procID)
                AudioDeviceDestroyIOProcID(aggregateID, procID)
            }
            AudioHardwareDestroyAggregateDevice(aggregateID)
        }
        if tapID != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tapID) }
        procID = nil
        aggregateID = kAudioObjectUnknown
        tapID = kAudioObjectUnknown
        isRunning = false
    }

    /// Downmix whatever layout arrives (interleaved or not) to mono.
    private func consume(_ input: UnsafePointer<AudioBufferList>) {
        let list = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        var frames = 0
        var channels = 0
        for (index, buffer) in list.enumerated() {
            let ch = Int(buffer.mNumberChannels)
            guard ch > 0, let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
            let f = Int(buffer.mDataByteSize) / (MemoryLayout<Float>.size * ch)
            if index == 0 || frames == 0 {
                frames = min(f, mono.count)
                for i in 0..<frames { mono[i] = 0 }
            }
            let n = min(f, frames)
            for i in 0..<n {
                var s: Float = 0
                for c in 0..<ch { s += data[i * ch + c] }
                mono[i] += s
            }
            channels += ch
        }
        guard frames > 0, channels > 0 else { return }
        let scale = 1 / Float(channels)
        for i in 0..<frames { mono[i] *= scale }
        mono.withUnsafeBufferPointer { handler(UnsafeBufferPointer(rebasing: $0[0..<frames]), sampleRate) }
    }

    // MARK: Device helpers

    static func defaultOutputDeviceID() -> AudioObjectID {
        var id = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultSystemOutputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &id)
        return id
    }

    static func defaultOutputDeviceUID() throws -> String {
        let id = defaultOutputDeviceID()
        guard id != kAudioObjectUnknown else { throw TapError.os("Finding the output device", -1) }
        var uid: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyDeviceUID,
                                              mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        let err = AudioObjectGetPropertyData(id, &addr, 0, nil, &size, &uid)
        guard err == noErr, let value = uid?.takeRetainedValue() else {
            throw TapError.os("Reading the output device ID", err)
        }
        return value as String
    }
}
