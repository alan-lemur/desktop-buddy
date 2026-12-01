import AppKit
import BuddyCore
import QuartzCore

/// Wires everything together for one on-screen character:
///
///   sensing (10 Hz timer) ──► BehaviorEngine ──► state / look / beat
///                                                   │
///   display link (20–60 fps) ──► Animator ──► Pose ──► CharacterView
///
/// The two loops are independent: behavior decides *what* to do at a low rate;
/// animation runs on the display clock and only reads the latest decision.
@MainActor
final class BuddyController: NSObject, CharacterViewDelegate {
    private let settings: Settings
    private let audio: AudioListener
    private let timer: TimerController
    private let modes: ModeController
    private var loggedMode: BuddyMode?
    private let panel: BuddyPanel
    private let view: CharacterView
    private let animator = Animator(seed: UInt64.random(in: 1...UInt64.max))
    private let engine = BehaviorEngine(seed: UInt64.random(in: 1...UInt64.max))
    private var typing = TypingDetector(sustainThreshold: 40)

    private var displayLink: CADisplayLink?
    private var behaviorTimer: Timer?
    private var lastFrame: CFTimeInterval?
    private var output = BehaviorOutput()

    private var lastMouse: NSPoint?
    private var lastMouseTime: CFTimeInterval = 0
    private var cursorSpeed = 0.0
    private var pendingClick = false
    private var pendingFood: FoodKind?
    private var isDragging = false
    private var dragVelocity = 0.0
    private var isRunning = false
    private var isSuspended = false
    private var walkCarry: CGFloat = 0
    private var lastRendered = Pose()
    private var pendingMotion = 0.0
    private var rig: CharacterRig
    // Opt-in diagnostics: `defaults write app.desktopbuddy.DesktopBuddy debugLog -bool YES`
    private let debugLog = DebugLog.enabled
    private var framesFired = 0
    private var framesRendered = 0
    private var lastStatsTime: CFTimeInterval = 0
    private var loggedState: BuddyState?
    private var lastRenderTime: CFTimeInterval = 0

    init(settings: Settings, audio: AudioListener, timer: TimerController, modes: ModeController) {
        self.settings = settings
        self.audio = audio
        self.timer = timer
        self.modes = modes
        let size = Self.windowSize(for: settings.size.points)
        panel = BuddyPanel(size: size)
        view = CharacterView(frame: NSRect(origin: .zero, size: size))
        rig = CharacterCatalog.make(settings.character)
        super.init()
        view.rig = rig
        view.characterHeight = settings.size.points
        view.delegate = self
        panel.contentView = view
        placeAtSavedOrDefaultPosition()
        NotificationCenter.default.addObserver(self, selector: #selector(occlusionChanged),
                                               name: NSWindow.didChangeOcclusionStateNotification, object: panel)
    }

    var caption: String {
        let who = settings.character
        return who.displayName + (who.isPlural ? " are " : " is ") + (settings.isPaused ? "resting (paused)" : engine.state.caption)
    }

    /// Swap the character. Behavior state carries over; they arrive with a happy hop.
    func applyCharacter() {
        rig = CharacterCatalog.make(settings.character)
        view.rig = rig
        pendingClick = true
        lastRendered = Pose(); lastRenderTime = 0
    }

    // MARK: Lifecycle

    func show() {
        guard !isRunning else { return }
        isRunning = true
        panel.orderFrontRegardless()
        startLoops()
    }

    func hide() {
        guard isRunning else { return }
        isRunning = false
        stopLoops()
        saveAnchor()
        panel.orderOut(nil)
    }

    /// System sleep / screens asleep: stop all work but stay on screen.
    func suspend() {
        isSuspended = true
        stopLoops()
    }

    func resume() {
        isSuspended = false
        if isRunning { startLoops() }
        ensureOnScreen()
    }

    private func startLoops() {
        guard !isSuspended else { return }
        if displayLink == nil {
            let link = view.displayLink(target: self, selector: #selector(step(_:)))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 60, preferred: 30)
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
        displayLink?.isPaused = false
        lastFrame = nil
        if behaviorTimer == nil {
            let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.tick() }
            }
            t.tolerance = 0.03
            RunLoop.main.add(t, forMode: .common)
            behaviorTimer = t
        }
    }

    private func stopLoops() {
        displayLink?.invalidate()
        displayLink = nil
        behaviorTimer?.invalidate()
        behaviorTimer = nil
    }

    @objc private func occlusionChanged() {
        // Nothing to draw while fully covered (e.g. a full-screen app on this space).
        displayLink?.isPaused = !panel.occlusionState.contains(.visible)
        lastFrame = nil
    }

    // MARK: Behavior tick (10 Hz)

    private func tick() {
        let now = CACurrentMediaTime()
        var p = Perception()
        p.now = now
        p.characterSize = Double(settings.size.points)
        p.secondsSinceInput = InputActivity.secondsSinceAnyInput()
        p.typing = typing.update(now: now, secondsSinceKey: InputActivity.secondsSinceKeyPress())

        // Cursor relative to the character's face.
        let mouse = NSEvent.mouseLocation
        if let last = lastMouse {
            let dt = max(now - lastMouseTime, 1e-3)
            let v = Double(hypot(mouse.x - last.x, mouse.y - last.y)) / dt
            cursorSpeed = cursorSpeed * 0.5 + v * 0.5
        }
        lastMouse = mouse
        lastMouseTime = now
        let face = screenPoint(of: rig.face(pose: view.pose))
        p.cursor = CursorInfo(offset: Vec2(Double(mouse.x - face.x), Double(mouse.y - face.y)), speed: cursorSpeed)

        if let screen = panel.screen ?? NSScreen.main {
            let vf = screen.visibleFrame
            let margin = settings.size.points * 0.45
            p.roomLeft = Double(anchor.x - vf.minX - margin)
            p.roomRight = Double(vf.maxX - anchor.x - margin)
            p.screenCenterDirection = Vec2(Double(vf.midX - face.x), Double(vf.midY - face.y)).normalized
        }

        p.audio = audio.scene
        p.isDragging = isDragging
        p.clicked = pendingClick
        pendingClick = false
        p.timer = timer.cue()
        p.mode = modes.mode
        if debugLog, p.mode != loggedMode { loggedMode = p.mode; DebugLog.write("mode=\(p.mode.rawValue) from \(modes.source)") }
        if p.mode == .lockedIn { pendingFood = nil; p.clicked = false }
        if let f = pendingFood { p.fed = (f, settings.character.favoriteFoods.contains(f)); pendingFood = nil }

        output = engine.update(p, settings.behavior)
        if debugLog {
            if output.state != loggedState {
                loggedState = output.state
                DebugLog.write(String(format: "state=%@ audio=%@ music=%.2f speech=%.2f bpm=%.0f idle=%.0fs typing=%.0fs",
                                      output.state.rawValue, p.audio.kind.rawValue, p.audio.musicConfidence,
                                      p.audio.speechConfidence, p.audio.bpm, p.secondsSinceInput, p.typing.sessionSeconds))
            }
            if now - lastStatsTime > 10 {
                DebugLog.write(String(format: "stats fired=%d rendered=%d over %.0fs state=%@ audio=%@ level=%.2f",
                                      framesFired, framesRendered, now - lastStatsTime, output.state.rawValue,
                                      p.audio.kind.rawValue, p.audio.level))
                framesFired = 0
                framesRendered = 0
                lastStatsTime = now
            }
        }
        animator.play(output.state, variant: output.variant)
        displayLink?.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 60,
                                                                preferred: Float(frameRate(for: output.state)))
    }

    private func frameRate(for state: BuddyState) -> Double {
        switch state {
        // 30 fps is plenty for cartoon motion and halves the work; skipping identical
        // frames (see `step`) brings calm states well below that.
        case .dance, .carried, .walk, .surprise, .happy, .alarm, .eat: return 30
        case .sleep, .study: return 15
        default: return 24
        }
    }

    // MARK: Frame (display link)

    @objc private func step(_ link: CADisplayLink) {
        let now = link.targetTimestamp
        let dt = lastFrame.map { now - $0 } ?? 1.0 / 60
        lastFrame = now

        var inputs = AnimatorInputs()
        inputs.lookTarget = output.lookTarget
        inputs.intensity = settings.intensity.value
        inputs.excitement = output.excitement
        inputs.dragVelocity = dragVelocity
        inputs.targetBPM = output.targetBPM
        inputs.observedBeatPhase = output.beatPhase(at: CACurrentMediaTime())
        inputs.beatConfidence = output.beatConfidence
        inputs.beatEnergy = output.beatEnergy
        inputs.beatFromMusic = output.beatFromMusic
        inputs.timer = timer.cue()
        inputs.headphones = modes.mode == .headphones

        framesFired += 1
        let rig = self.rig
        animator.anchorProvider = { [weak self] a, p in rig.anchor(a, pose: self?.view.pose ?? p) }
        let raw = animator.update(dt: dt, inputs: inputs)
        var info = RigInfo()
        info.state = animator.state; info.variant = animator.variant; info.elapsed = animator.stateElapsed; info.dt = dt
        info.beatPhase = animator.beatClock.phase; info.bpm = animator.beatClock.bpm; info.energy = inputs.beatEnergy
        info.music = inputs.beatFromMusic; info.look = inputs.lookTarget; info.intensity = inputs.intensity; info.dragVelocity = dragVelocity
        info.timer = inputs.timer
        info.hat = settings.hat(for: settings.character)
        let half = Double(view.bounds.width / 2 / view.scale) - 6
        info.roomLeft = half; info.roomRight = half
        info.anchorX = Double(panel.frame.midX / view.scale)
        // Rigs simulate every frame (tails, wool, the balls' physics) even when drawing is skipped.
        let pose = rig.update(dt: dt, pose: raw, info: info)
        pendingMotion += rig.motion * Double(view.scale)
        let particles = animator.particles.particles
        // Skip frames that would look the same (most idle frames move < 1/3 pt).
        let moved = pose.visualDistance(to: lastRendered) * Double(view.scale) + pendingMotion
        if moved > 0.4 || !particles.isEmpty || !view.particles.isEmpty || now - lastRenderTime > 0.25 {
            pendingMotion = 0
            view.pose = pose
            view.particles = particles
            view.render()
            framesRendered += 1
            lastRendered = pose
            lastRenderTime = now
        }

        if output.state == .walk, !isDragging, output.walkSpeed != 0 {
            moveAnchor(dx: CGFloat(output.walkSpeed * dt))
        }
        updateClickThrough()
    }

    /// Only the character's body accepts clicks; everything else passes through.
    private func updateClickThrough() {
        let mouse = NSEvent.mouseLocation
        var onCharacter = false
        if panel.frame.contains(mouse) {
            let local = view.convert(panel.convertPoint(fromScreen: mouse), from: nil)
            onCharacter = view.isOnCharacter(local)
        }
        // Locked In: the character can't be clicked, dragged or fed until the session ends.
        let ignore = modes.isLockedIn || !(onCharacter || view.isDragging)
        if panel.ignoresMouseEvents != ignore { panel.ignoresMouseEvents = ignore }
    }

    // MARK: CharacterViewDelegate

    func characterDragBegan() {
        isDragging = true
        tick()
    }

    func characterDragged(velocityX: Double) { dragVelocity = velocityX }

    func characterDragEnded() {
        isDragging = false
        dragVelocity = 0
        ensureOnScreen()
        saveAnchor()
        tick()
    }

    /// Give the companion a snack (from the menu bar).
    func feed(_ food: FoodKind) {
        guard !modes.isLockedIn else { return }
        if !settings.isVisible { settings.isVisible = true }
        pendingFood = food
        tick()
    }

    var isFull: Bool { engine.isFull }

    func characterClicked() {
        // Clicking the character is the quickest way to silence the alarm.
        if timer.isRinging { timer.stop() }
        pendingClick = true
    }

    // MARK: Placement

    static func windowSize(for height: CGFloat) -> NSSize {
        NSSize(width: (height * 1.7).rounded(), height: (height * 1.45).rounded())
    }

    /// Ground point under the character, in global screen coordinates.
    private var anchor: CGPoint {
        CGPoint(x: panel.frame.midX, y: panel.frame.minY + view.groundInset)
    }

    private func setAnchor(_ a: CGPoint) {
        let s = panel.frame.size
        panel.setFrameOrigin(NSPoint(x: (a.x - s.width / 2).rounded(), y: (a.y - view.groundInset).rounded()))
    }

    /// Walk the window sideways, accumulating fractions so slow strolls still move.
    private func moveAnchor(dx: CGFloat) {
        walkCarry += dx
        let whole = walkCarry.rounded(.towardZero)
        guard whole != 0 else { return }
        walkCarry -= whole
        panel.setFrameOrigin(NSPoint(x: panel.frame.minX + whole, y: panel.frame.minY))
    }

    private func screenPoint(of v: Vec2) -> CGPoint {
        let p = view.viewPoint(v)
        return CGPoint(x: panel.frame.minX + p.x, y: panel.frame.minY + p.y)
    }

    private func defaultAnchor() -> CGPoint {
        let vf = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return CGPoint(x: vf.maxX - settings.size.points * 0.9, y: vf.minY)
    }

    private func placeAtSavedOrDefaultPosition() {
        if let saved = settings.savedAnchor, NSScreen.screens.contains(where: { $0.frame.contains(saved) }) {
            setAnchor(saved)
        } else {
            setAnchor(defaultAnchor())
        }
        ensureOnScreen()
    }

    /// Keep the character fully reachable after drags, resolution or monitor changes.
    func ensureOnScreen() {
        let a = anchor
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(a) })
            ?? NSScreen.screens.min(by: { distance($0.frame, a) < distance($1.frame, a) }) else { return }
        let vf = screen.visibleFrame
        let h = settings.size.points
        var c = a
        c.x = min(max(c.x, vf.minX + h * 0.4), vf.maxX - h * 0.4)
        c.y = min(max(c.y, vf.minY), vf.maxY - h * 1.15)
        if c != a { setAnchor(c) }
    }

    private func distance(_ r: NSRect, _ p: CGPoint) -> CGFloat {
        let dx = max(r.minX - p.x, 0, p.x - r.maxX)
        let dy = max(r.minY - p.y, 0, p.y - r.maxY)
        return hypot(dx, dy)
    }

    func resetPosition() {
        setAnchor(defaultAnchor())
        saveAnchor()
    }

    func saveAnchor() { settings.savedAnchor = anchor }

    func applySize() {
        let a = anchor
        let h = settings.size.points
        let size = Self.windowSize(for: h)
        panel.setContentSize(size)
        view.frame = NSRect(origin: .zero, size: size)
        view.characterHeight = h
        setAnchor(a)
        ensureOnScreen()
    }
}
