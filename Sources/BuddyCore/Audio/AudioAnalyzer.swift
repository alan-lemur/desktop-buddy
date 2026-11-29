import Accelerate
import Foundation

/// Fixed-capacity ring buffer of doubles (chronological read-out).
struct Ring {
    private var data: [Double]
    private var head = 0
    private(set) var count = 0
    let capacity: Int
    init(_ capacity: Int) { self.capacity = capacity; data = Array(repeating: 0, count: capacity) }
    mutating func append(_ v: Double) {
        data[head] = v
        head = (head + 1) % capacity
        count = min(count + 1, capacity)
    }
    /// The most recent `n` values, oldest first.
    func last(_ n: Int) -> [Double] {
        let k = min(n, count)
        var out = [Double](repeating: 0, count: k)
        for i in 0..<k { out[i] = data[(head - k + i + capacity) % capacity] }
        return out
    }
    mutating func removeAll() { head = 0; count = 0 }
}

/// Real-time, local, lightweight audio scene analysis.
///
/// Pipeline (all on the caller's queue, never the main thread):
///   mono samples → decimate to ~12 kHz → 512-pt FFT every 256 samples (~47 fps)
///   → per-frame features (RMS, spectral flux onset strength, band ratios, flatness)
///   → every ~0.25 s: tempo by onset autocorrelation, beat phase by comb matching,
///     and heuristic music / speech scores with smoothing + hysteresis.
///
/// Nothing is stored beyond a few seconds of *features*; audio samples are
/// discarded as soon as each frame is analyzed.
public final class AudioAnalyzer {
    public private(set) var scene = AudioScene()
    /// Called after every analysis step (~4 Hz) on the processing queue.
    public var onScene: ((AudioScene) -> Void)?

    // Framing
    private let n = 512
    private let hop = 256
    private let log2n: vDSP_Length = 9
    private let fftSetup: FFTSetup
    private let window: [Float]
    private var decim = 4
    private var fs = 12000.0
    private var frameRate: Double { fs / Double(hop) }
    private var currentInputRate = 0.0
    private var accSum: Float = 0
    private var accCount = 0
    private var pending: [Float] = []
    private var windowed: [Float]
    private var re: [Float]
    private var im: [Float]
    private var power: [Float]
    private var prevLog: [Float]
    private var framesProcessed = 0
    private var framesSinceAnalysis = 0

    // Feature history
    private var onset = Ring(300)       // ~6.4 s
    private var rms = Ring(160)         // ~3.4 s
    private var speechRatio = Ring(160)
    private var lowRatio = Ring(160)
    private var flatness = Ring(160)

    // Smoothed state
    private var musicConf = 0.0
    private var speechConf = 0.0
    private var kind: AudioKind = .silence
    private var silentFor = 10.0
    private var programSeconds = 0.0
    private var musicFor = 0.0
    private var rhythmAvg = 0.0
    private var bpm = 0.0
    private var bpmCandidate = 0.0
    private var bpmCandidateHits = 0
    private var onsetPeak = 1e-6
    private var excitement = 0.0

    public init() {
        fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))!
        window = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: n, isHalfWindow: false)
        windowed = [Float](repeating: 0, count: n)
        re = [Float](repeating: 0, count: n / 2)
        im = [Float](repeating: 0, count: n / 2)
        power = [Float](repeating: 0, count: n / 2)
        prevLog = [Float](repeating: 0, count: n / 2)
        pending.reserveCapacity(4096)
    }

    deinit { vDSP_destroy_fftsetup(fftSetup) }

    public func reset() {
        pending.removeAll(keepingCapacity: true)
        accSum = 0; accCount = 0
        onset.removeAll(); rms.removeAll(); speechRatio.removeAll(); lowRatio.removeAll(); flatness.removeAll()
        musicConf = 0; speechConf = 0; kind = .silence; silentFor = 10; programSeconds = 0
        musicFor = 0; rhythmAvg = 0
        bpm = 0; bpmCandidate = 0; bpmCandidateHits = 0; excitement = 0
        for i in prevLog.indices { prevLog[i] = 0 }
        scene = AudioScene()
    }

    /// Feed mono samples (any sample rate ≥ 12 kHz).
    public func process(mono: UnsafeBufferPointer<Float>, sampleRate: Double) {
        if sampleRate != currentInputRate {
            currentInputRate = sampleRate
            decim = max(1, Int((sampleRate / 12000).rounded()))
            fs = sampleRate / Double(decim)
        }
        for x in mono {
            accSum += x
            accCount += 1
            if accCount == decim {
                pending.append(accSum / Float(decim))
                accSum = 0
                accCount = 0
            }
        }
        while pending.count >= n {
            analyzeFrame()
            pending.removeFirst(hop)
        }
    }

    public func process(mono: [Float], sampleRate: Double) {
        mono.withUnsafeBufferPointer { process(mono: $0, sampleRate: sampleRate) }
    }

    // MARK: - Per-frame features

    private func analyzeFrame() {
        framesProcessed += 1
        var meanSquare: Float = 0
        pending.withUnsafeBufferPointer { vDSP_measqv($0.baseAddress!, 1, &meanSquare, vDSP_Length(n)) }
        let frameRMS = Double(meanSquare).squareRoot()
        rms.append(frameRMS)

        if frameRMS < 1e-5 {
            // Digital silence: skip the FFT entirely.
            onset.append(0); speechRatio.append(0); lowRatio.append(0); flatness.append(1)
            for i in prevLog.indices { prevLog[i] = 0 }
        } else {
            computeSpectrum()
            let binHz = fs / Double(n)
            let half = n / 2
            var flux: Float = 0, total = 0.0, speech = 0.0, low = 0.0
            var logSum = 0.0, linSum = 0.0, flatCount = 0
            for k in 1..<half {
                let hz = Double(k) * binHz
                let p = Double(power[k])
                let mag = Float(sqrt(p)) / Float(n)
                let lg = log1pf(1000 * mag)
                let d = lg - prevLog[k]
                if d > 0 { flux += hz < 250 ? d * 1.5 : d }
                prevLog[k] = lg
                if hz >= 40, hz <= 5500 { total += p }
                if hz >= 300, hz <= 3400 { speech += p }
                if hz >= 40, hz < 250 { low += p }
                if hz >= 100, hz <= 4000 { logSum += log(p + 1e-12); linSum += p; flatCount += 1 }
            }
            onset.append(Double(flux))
            speechRatio.append(total > 0 ? speech / total : 0)
            lowRatio.append(total > 0 ? low / total : 0)
            let am = linSum / Double(max(flatCount, 1))
            flatness.append(am > 0 ? exp(logSum / Double(max(flatCount, 1))) / am : 1)
        }

        framesSinceAnalysis += 1
        if framesSinceAnalysis >= 12 {
            framesSinceAnalysis = 0
            analyzeScene(step: 12 / frameRate)
        }
    }

    private func computeSpectrum() {
        pending.withUnsafeBufferPointer { src in
            windowed.withUnsafeMutableBufferPointer { dst in
                vDSP_vmul(src.baseAddress!, 1, window, 1, dst.baseAddress!, 1, vDSP_Length(n))
            }
        }
        re.withUnsafeMutableBufferPointer { rp in
            im.withUnsafeMutableBufferPointer { ip in
                var split = DSPSplitComplex(realp: rp.baseAddress!, imagp: ip.baseAddress!)
                windowed.withUnsafeBytes { raw in
                    vDSP_ctoz(raw.bindMemory(to: DSPComplex.self).baseAddress!, 2, &split, 1, vDSP_Length(n / 2))
                }
                vDSP_fft_zrip(fftSetup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
                power.withUnsafeMutableBufferPointer { pp in
                    vDSP_zvmags(&split, 1, pp.baseAddress!, 1, vDSP_Length(n / 2))
                }
            }
        }
    }

    // MARK: - Scene analysis (~4 Hz)

    private func analyzeScene(step: Double) {
        let fr = frameRate
        let recent = rms.last(Int(0.5 * fr))
        let recentMean = recent.reduce(0, +) / Double(max(recent.count, 1))
        let level = clamp((20 * log10(recentMean + 1e-9) + 55) / 45, 0, 1)
        let active = recentMean > 0.0015

        silentFor = active ? 0 : silentFor + step
        var s = AudioScene()
        s.time = Double(framesProcessed * hop) / fs
        s.level = level

        // Sudden loudness jumps ("excitement"), e.g. an explosion in a film.
        let window3 = rms.last(Int(3 * fr))
        let base = median(window3)
        let short = rms.last(12).reduce(0, +) / 12
        if short > 3.2 * base, short > 0.01 { excitement = 1 } else { excitement *= 0.8 }
        s.excitement = excitement

        if silentFor > 1.5 {
            musicConf *= 0.7
            speechConf *= 0.7
            rhythmAvg *= 0.7
            kind = .silence
            if silentFor > 8 { programSeconds = 0 }
            s.kind = .silence
            s.musicConfidence = musicConf
            s.speechConfidence = speechConf
            s.programSeconds = programSeconds
            publish(s)
            return
        }

        // Tempo and beat phase.
        let (rhythmNow, period, phase) = estimateTempo()
        rhythmAvg += (rhythmNow - rhythmAvg) * 0.25
        let rhythm = rhythmAvg
        s.rhythmicity = rhythm
        if let period {
            let measured = 60 * fr / period
            if bpm == 0 || abs(measured - bpm) / max(bpm, 1) < 0.04 {
                bpm = bpm == 0 ? measured : 0.8 * bpm + 0.2 * measured
                bpmCandidateHits = 0
            } else if abs(measured - bpmCandidate) / max(bpmCandidate, 1) < 0.04 {
                bpmCandidateHits += 1
                if bpmCandidateHits >= 3 { bpm = measured; bpmCandidateHits = 0 }
            } else {
                bpmCandidate = measured
                bpmCandidateHits = 1
            }
            s.beatPhase = phase
        }
        s.bpm = bpm
        s.beatConfidence = rhythm

        // Music vs speech heuristics over the last ~3 s of non-silent audio.
        let mean = window3.reduce(0, +) / Double(max(window3.count, 1))
        let variance = window3.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(max(window3.count, 1))
        let cv = mean > 0 ? variance.squareRoot() / mean : 0
        let pauseFrac = Double(window3.filter { $0 < 0.25 * mean }.count) / Double(max(window3.count, 1))
        let voiced = Array(zip(window3, zip(speechRatio.last(window3.count), zip(lowRatio.last(window3.count), flatness.last(window3.count)))))
            .filter { $0.0 > 0.3 * mean }
        let vc = Double(max(voiced.count, 1))
        let spRatio = voiced.reduce(0) { $0 + $1.1.0 } / vc
        let loRatio = voiced.reduce(0) { $0 + $1.1.1.0 } / vc
        let flat = voiced.reduce(0) { $0 + $1.1.1.1 } / vc

        var speechScore = 0.35 * ramp(cv, 0.45, 0.95) + 0.25 * ramp(pauseFrac, 0.04, 0.2)
            + 0.25 * ramp(spRatio, 0.45, 0.75) + 0.15 * (1 - ramp(rhythm, 0.2, 0.5))
        speechScore *= 1 - ramp(flat, 0.35, 0.55)
        // A steady beat is required for "music"; the other cues only scale it.
        var musicScore = ramp(rhythm, 0.2, 0.5) * (0.55 + 0.2 * (1 - ramp(pauseFrac, 0.05, 0.25))
            + 0.15 * (1 - ramp(cv, 0.5, 1.0)) + 0.1 * ramp(loRatio, 0.1, 0.35))
        musicScore *= 1 - ramp(flat, 0.45, 0.65)

        musicConf += (musicScore - musicConf) * 0.15
        speechConf += (speechScore - speechConf) * 0.15

        switch kind {
        case .music where musicConf > 0.4: kind = .music
        case .speech where speechConf > 0.35 && musicConf < 0.55: kind = .speech
        default:
            if musicConf > 0.6, musicConf > speechConf + 0.15 {
                kind = .music
            } else if speechConf > 0.5 {
                kind = .speech
            } else {
                kind = .other
            }
        }
        s.kind = kind
        s.musicConfidence = musicConf
        s.speechConfidence = speechConf

        // Continuous program audio (films, videos, podcasts) → "watching something".
        // A song on its own resets it; music inside an ongoing film does not.
        musicFor = kind == .music ? musicFor + step : 0
        if musicFor > 20, programSeconds < 60 {
            programSeconds = 0
        } else if kind != .music {
            programSeconds += step
        }
        s.programSeconds = programSeconds

        let on = onset.last(Int(2 * fr))
        let onMean = on.reduce(0, +) / Double(max(on.count, 1))
        onsetPeak = max(onsetPeak * 0.995, onMean)
        s.energy = clamp(0.35 * level + 0.35 * ramp(onMean / onsetPeak, 0.2, 1) + 0.3 * ramp(bpm, 80, 140), 0, 1)
        publish(s)
    }

    private func publish(_ s: AudioScene) {
        scene = s
        onScene?(s)
    }

    /// Autocorrelation of the onset envelope over 50–200 BPM.
    /// Returns (rhythmicity 0...1, beat period in frames, phase in the current beat).
    private func estimateTempo() -> (Double, Double?, Double) {
        let fr = frameRate
        let raw = onset.last(onset.capacity)
        guard raw.count >= Int(4.5 * fr) else { return (0, nil, 0) }
        let fullness = Double(raw.count) / Double(onset.capacity)
        // Detrend with a ~0.3 s moving average and half-wave rectify.
        let w = max(3, Int(0.3 * fr))
        var env = [Double](repeating: 0, count: raw.count)
        var run = 0.0
        for i in 0..<raw.count {
            run += raw[i]
            if i >= w { run -= raw[i - w] }
            let avg = run / Double(min(i + 1, w))
            env[i] = max(0, raw[i] - avg)
        }
        let count = env.count
        var acf0 = 0.0
        for v in env { acf0 += v * v }
        acf0 /= Double(count)
        guard acf0 > 1e-9 else { return (0, nil, 0) }

        let minLag = max(2, Int(60 * fr / 200)), maxLag = min(count / 2, Int(60 * fr / 50))
        guard maxLag > minLag + 2 else { return (0, nil, 0) }
        var acf = [Double](repeating: 0, count: maxLag + 2)
        for lag in (minLag - 1)...(maxLag + 1) {
            var sum = 0.0
            for i in 0..<(count - lag) { sum += env[i] * env[i + lag] }
            acf[lag] = sum / Double(count - lag) / acf0
        }
        // Search tempo on a fine BPM grid with fractional lags (linear interpolation of
        // the ACF). Integer lags alone mis-handle tempi like 120 BPM (23.4 frames) and
        // let 3:2 aliases win.
        func acfAt(_ lag: Double) -> Double {
            guard lag >= Double(minLag - 1), lag <= Double(maxLag + 1) else { return 0 }
            let i = Int(floor(lag)), f = lag - floor(lag)
            return i + 1 < acf.count ? acf[i] * (1 - f) + acf[i + 1] * f : acf[i]
        }
        var period = Double(minLag)
        var bestScore = -1.0
        var candidate = 55.0
        while candidate <= 190 {
            let lag = 60 * fr / candidate
            let prior = exp(-0.5 * pow(log2(candidate / 120) / 0.8, 2))
            // True beats repeat: reward periodicity at 2x the lag too.
            let dbl = acfAt(2 * lag) > 0 ? acfAt(2 * lag) : acfAt(lag)
            let score = (acfAt(lag) + 0.5 * dbl) * prior
            if score > bestScore { bestScore = score; period = lag }
            candidate += 0.5
        }
        let b = acfAt(period)

        let range = Array(acf[minLag...maxLag]).sorted()
        let med = range[range.count / 2]
        let rhythm = clamp(2.2 * (b - med), 0, 1) * fullness

        // Phase: which offset of a beat comb best matches the recent onsets.
        let p = max(2, Int(period.rounded()))
        var bestOffset = 0
        var bestComb = -1.0
        for o in 0..<p {
            var sum = 0.0
            for k in 0..<4 {
                let idx = count - 1 - o - Int((Double(k) * period).rounded())
                if idx >= 0 { sum += env[idx] * (1 - 0.15 * Double(k)) }
            }
            if sum > bestComb { bestComb = sum; bestOffset = o }
        }
        return (rhythm, period, Double(bestOffset) / period)
    }

    private func median(_ v: [Double]) -> Double {
        guard !v.isEmpty else { return 0 }
        let s = v.sorted()
        return s[s.count / 2]
    }
}
