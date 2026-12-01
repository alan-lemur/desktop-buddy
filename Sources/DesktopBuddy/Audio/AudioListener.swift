import AppKit
import BuddyCore
import CoreAudio
import QuartzCore

/// Owns system audio capture + analysis and exposes the latest `AudioScene`.
///
/// Capture runs only while audio reactions are wanted (visible, not paused, and
/// music or speech reactions enabled). It stops during system sleep and restarts
/// when the output device changes (e.g. headphones plugged in).
@MainActor
final class AudioListener {
    enum Status: Equatable {
        case off
        case listening
        case unavailable(String)

        var menuTitle: String {
            switch self {
            case .off: return "Listening: off"
            case .listening: return "Listening locally (nothing recorded)"
            case let .unavailable(why): return "Listening unavailable: \(why)"
            }
        }
    }

    private(set) var status: Status = .off
    var onStatusChange: (() -> Void)?

    private let queue = DispatchQueue(label: "app.desktopbuddy.audio", qos: .utility)
    private nonisolated(unsafe) let analyzer = AudioAnalyzer()
    private let sceneLock = NSLock()
    private nonisolated(unsafe) var latest = AudioScene.silent
    private var tap: AnyObject?
    private var wanted = false
    private var suspended = false
    private var deviceListener: AudioObjectPropertyListenerBlock?

    init() {
        analyzer.onScene = { [weak self] scene in
            guard let self else { return }
            var s = scene
            s.wallTime = CACurrentMediaTime()
            self.sceneLock.lock()
            self.latest = s
            self.sceneLock.unlock()
        }
        watchDefaultOutputDevice()
    }

    private var ignoring = false

    /// Thread-safe snapshot of the most recent analysis.
    var scene: AudioScene {
        sceneLock.lock()
        defer { sceneLock.unlock() }
        return status == .listening && !ignoring ? latest : .silent
    }

    /// While our own alarm rings, don't mistake it for music. Afterwards, start
    /// the analysis fresh so the alarm leaves no trace in its history.
    func setIgnoring(_ on: Bool) {
        ignoreGeneration += 1
        if on { ignoring = true; return }
        // Keep ignoring a moment longer: buffers already captured still contain the alarm.
        let gen = ignoreGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.ignoreGeneration == gen else { return }
                let analyzer = self.analyzer
                self.queue.async { analyzer.reset() }
                self.sceneLock.lock(); self.latest = .silent; self.sceneLock.unlock()
                self.ignoring = false
            }
        }
    }
    private var ignoreGeneration = 0

    func setWanted(_ on: Bool) {
        wanted = on
        reconcile()
    }

    func suspend() {
        suspended = true
        reconcile()
    }

    func resume() {
        suspended = false
        reconcile()
    }

    private func reconcile() {
        let shouldRun = wanted && !suspended
        if shouldRun, tap == nil {
            startCapture()
        } else if !shouldRun, tap != nil {
            stopCapture()
            setStatus(.off)
        } else if !shouldRun {
            if case .unavailable = status {} else { setStatus(.off) }
        }
    }

    private func startCapture() {
        guard #available(macOS 14.2, *) else {
            setStatus(.unavailable("requires macOS 14.2"))
            return
        }
        let analyzer = self.analyzer
        queue.sync { analyzer.reset() }
        let t = SystemAudioTap(queue: queue) { samples, rate in
            analyzer.process(mono: samples, sampleRate: rate)
        }
        do {
            try t.start()
            tap = t
            setStatus(.listening)
        } catch {
            tap = nil
            setStatus(.unavailable("\(error)"))
        }
    }

    private func stopCapture() {
        if #available(macOS 14.2, *), let t = tap as? SystemAudioTap { t.stop() }
        tap = nil
        sceneLock.lock()
        latest = .silent
        sceneLock.unlock()
    }

    private func restart() {
        guard tap != nil else { return }
        stopCapture()
        startCapture()
    }

    private func setStatus(_ s: Status) {
        guard s != status else { return }
        status = s
        onStatusChange?()
    }

    private func watchDefaultOutputDevice() {
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultSystemOutputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            Task { @MainActor in self?.restart() }
        }
        deviceListener = block
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &addr, .main, block)
    }
}
