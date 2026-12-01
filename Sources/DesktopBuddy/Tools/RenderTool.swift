import AppKit
import BuddyCore

/// Offline rendering used for development and packaging:
///   --render-gallery <out.png>        contact sheet of every state (visual QA)
///   --render-sequence <state> <dir>   PNG frames of one state over time
///   --render-icon <out.png> <pixels>  app icon artwork
enum RenderTool {
    static func run(_ args: [String]) -> Int32 {
        if let i = args.firstIndex(of: "--render-gallery"), i + 1 < args.count {
            let who = i + 2 < args.count ? CharacterID(rawValue: args[i + 2]) ?? .sprig : .sprig
            return gallery(to: args[i + 1], character: who)
        }
        if let i = args.firstIndex(of: "--render-sequence"), i + 2 < args.count,
           let state = BuddyState(rawValue: args[i + 1]) {
            return sequence(state, dir: args[i + 2])
        }
        if let i = args.firstIndex(of: "--render-cast"), i + 1 < args.count {
            let ids = args.dropFirst(i + 2).compactMap { CharacterID(rawValue: $0) }
            return castSheet(to: args[i + 1], ids: ids.isEmpty ? CharacterID.allCases : ids)
        }
        if let i = args.firstIndex(of: "--render-food"), i + 1 < args.count { return foodSheet(to: args[i + 1]) }
        if let i = args.firstIndex(of: "--render-hats"), i + 1 < args.count {
            return hatSheet(to: args[i + 1], on: i + 2 < args.count ? CharacterID(rawValue: args[i + 2]) : nil)
        }
        if let i = args.firstIndex(of: "--render-modes"), i + 1 < args.count {
            let ids = args.dropFirst(i + 2).compactMap { CharacterID(rawValue: $0) }
            return modeSheet(to: args[i + 1], ids: ids.isEmpty ? CharacterID.allCases : ids)
        }
        if let i = args.firstIndex(of: "--render-timer"), i + 1 < args.count {
            return timerSheet(to: args[i + 1])
        }
        if let i = args.firstIndex(of: "--render-icon"), i + 2 < args.count, let px = Int(args[i + 2]) {
            return icon(to: args[i + 1], pixels: px)
        }
        FileHandle.standardError.write("usage: --render-gallery out.png | --render-sequence state dir | --render-icon out.png px\n".data(using: .utf8)!)
        return 2
    }

    /// Simulate the animator and a character rig for `seconds` in `state`.
    static func simulate(_ state: BuddyState, seconds: Double, variant: Int = 0, rig: CharacterRig = SprigRig(),
                         timer: ((Double) -> TimerCue?)? = nil, headphones: Bool = false, hat: String? = nil) -> (Pose, [Particle]) {
        let anim = Animator(seed: 3)
        var inputs = AnimatorInputs()
        inputs.headphones = headphones
        inputs.targetBPM = 122
        inputs.beatEnergy = 0.8
        inputs.beatFromMusic = true
        inputs.beatConfidence = 1
        if state == .curious || state == .surprise { inputs.lookTarget = Vec2(0.8, 0.2) }
        if state == .listen || state == .popcorn { inputs.lookTarget = Vec2(-0.6, 0.3) }
        // Start from idle so blends behave as in the app.
        var pose = anim.update(dt: 1.0 / 60, inputs: inputs)
        anim.play(state, variant: variant)
        var shown = pose
        anim.anchorProvider = { a, p in rig.anchor(a, pose: shown) }
        var t = 0.0
        while t < seconds {
            if state == .carried { inputs.dragVelocity = 300 * sin(t * 3) }
            inputs.timer = timer?(t)
            pose = anim.update(dt: 1.0 / 60, inputs: inputs)
            var info = RigInfo()
            info.state = anim.state; info.variant = anim.variant; info.elapsed = anim.stateElapsed
            info.beatPhase = anim.beatClock.phase; info.bpm = anim.beatClock.bpm; info.energy = 0.8; info.music = true
            info.look = inputs.lookTarget; info.dragVelocity = inputs.dragVelocity; info.roomLeft = 72; info.roomRight = 72; info.anchorX = 0
            info.timer = inputs.timer
            info.hat = hat
            shown = rig.update(dt: 1.0 / 60, pose: pose, info: info)
            t += 1.0 / 60
        }
        return (shown, anim.particles.particles)
    }

    static func makeContext(_ w: Int, _ h: Int) -> CGContext {
        CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }

    static func write(_ ctx: CGContext, to path: String) -> Bool {
        guard let img = ctx.makeImage() else { return false }
        let rep = NSBitmapImageRep(cgImage: img)
        guard let data = rep.representation(using: .png, properties: [:]) else { return false }
        return (try? data.write(to: URL(fileURLWithPath: path))) != nil
    }

    static func gallery(to path: String, character: CharacterID) -> Int32 {
        let samples: [(String, BuddyState, Double, Int)] = [
            ("idle", .idle, 1.0, 0), ("look around", .lookAround, 1.2, 0), ("stretch", .stretch, 1.5, 0),
            ("yawn", .yawn, 1.2, 0), ("sit: dangle", .sit, 2.0, 0), ("sit: lap", .sit, 2.0, 1),
            ("sit: lean back", .sit, 2.0, 2), ("sleep", .sleep, 4.0, 0), ("dance a", .dance, 2.3, 0),
            ("dance b", .dance, 6.1, 0), ("dance spin", .dance, 9.9, 0), ("listen", .listen, 1.5, 0),
            ("popcorn reach", .popcorn, 1.55, 0), ("popcorn munch", .popcorn, 2.4, 0), ("surprise", .surprise, 0.35, 0),
            ("curious", .curious, 1.0, 0), ("happy", .happy, 0.3, 0), ("walk", .walk, 0.9, 1),
            ("carried", .carried, 0.8, 0), ("land", .land, 0.1, 0),
        ]
        let cell = 230, cols = 5
        let rows = (samples.count + cols - 1) / cols
        let ctx = makeContext(cell * cols, cell * rows)
        ctx.setFillColor(CGColor(srgbRed: 0.93, green: 0.94, blue: 0.96, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: cell * cols, height: cell * rows))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        for (i, s) in samples.enumerated() {
            let col = i % cols, row = rows - 1 - i / cols
            let ox = CGFloat(col * cell), oy = CGFloat(row * cell)
            ctx.setStrokeColor(CGColor(gray: 0.8, alpha: 1))
            ctx.stroke(CGRect(x: ox, y: oy, width: CGFloat(cell), height: CGFloat(cell)))
            let rig = CharacterCatalog.make(character)
            let (pose, particles) = simulate(s.1, seconds: s.2, variant: s.3, rig: rig)
            rig.draw(pose: pose, particles: particles, in: ctx,
                     origin: CGPoint(x: ox + CGFloat(cell) / 2, y: oy + 34), scale: 1.25)
            (s.0 as NSString).draw(at: NSPoint(x: ox + 8, y: oy + 8),
                                   withAttributes: [.font: NSFont.systemFont(ofSize: 13, weight: .medium),
                                                    .foregroundColor: NSColor.darkGray])
        }
        NSGraphicsContext.restoreGraphicsState()
        return write(ctx, to: path) ? 0 : 1
    }

    /// Every character with the timer: calm (each clock style), hopping near the end, and ringing.
    static func timerSheet(to path: String) -> Int32 {
        struct Sample { let label: String; let style: ClockStyle; let duration: Double; let elapsedAtEnd: Double; let simFor: Double }
        let samples = [
            Sample(label: "alarm clock", style: .alarm, duration: 300, elapsedAtEnd: 100, simFor: 1.5),
            Sample(label: "digital", style: .digital, duration: 300, elapsedAtEnd: 28, simFor: 1.5),
            Sample(label: "kitchen timer", style: .tomato, duration: 300, elapsedAtEnd: 160, simFor: 1.5),
            Sample(label: "hourglass hop", style: .hourglass, duration: 120, elapsedAtEnd: 113.3, simFor: 2.3),
            Sample(label: "ringing", style: .alarm, duration: 60, elapsedAtEnd: 61.3, simFor: 3.0),
        ]
        let cell = 230, cols = samples.count, rows = CharacterID.allCases.count
        let ctx = makeContext(cell * cols, cell * rows)
        ctx.setFillColor(CGColor(srgbRed: 0.93, green: 0.94, blue: 0.96, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: cell * cols, height: cell * rows))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        for (r, id) in CharacterID.allCases.enumerated() {
            for (c, s) in samples.enumerated() {
                let ox = CGFloat(c * cell), oy = CGFloat((rows - 1 - r) * cell)
                ctx.setStrokeColor(CGColor(gray: 0.8, alpha: 1))
                ctx.stroke(CGRect(x: ox, y: oy, width: CGFloat(cell), height: CGFloat(cell)))
                var timer = BuddyTimer()
                let start = s.elapsedAtEnd - s.simFor
                timer.startCountdown(s.duration, now: -start)
                let rig = CharacterCatalog.make(id)
                let state: BuddyState = s.elapsedAtEnd >= s.duration ? .alarm : .timer
                let (pose, particles) = simulate(state, seconds: s.simFor, rig: rig) { t in
                    _ = timer.update(now: t)
                    return timer.cue(now: t, style: s.style)
                }
                rig.draw(pose: pose, particles: particles, in: ctx, origin: CGPoint(x: ox + CGFloat(cell) / 2, y: oy + 34), scale: 1.25)
                (("\(id.displayName): \(s.label)") as NSString).draw(at: NSPoint(x: ox + 8, y: oy + 8),
                    withAttributes: [.font: NSFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.darkGray])
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        return write(ctx, to: path) ? 0 : 1
    }

    /// Companions (rows) in a handful of states (columns): a quick look at many characters at once.
    static func castSheet(to path: String, ids: [CharacterID]) -> Int32 {
        let states: [(String, BuddyState, Double, Int)] = [("idle", .idle, 1.2, 0), ("happy", .happy, 0.3, 0), ("dance", .dance, 2.3, 0),
            ("sit", .sit, 2.0, 0), ("sleep", .sleep, 4.0, 0), ("popcorn", .popcorn, 1.6, 0), ("timer", .timer, 1.5, 0), ("carried", .carried, 0.8, 0)]
        let cell = 170, cols = states.count, rows = ids.count
        let ctx = makeContext(cell * cols, cell * rows)
        ctx.setFillColor(CGColor(srgbRed: 0.93, green: 0.94, blue: 0.96, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: cell * cols, height: cell * rows))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        for (r, id) in ids.enumerated() {
            for (c, st) in states.enumerated() {
                let ox = CGFloat(c * cell), oy = CGFloat((rows - 1 - r) * cell)
                ctx.setStrokeColor(CGColor(gray: 0.8, alpha: 1)); ctx.stroke(CGRect(x: ox, y: oy, width: CGFloat(cell), height: CGFloat(cell)))
                var timer = BuddyTimer(); timer.startCountdown(300, now: -120)
                let rig = CharacterCatalog.make(id)
                let (pose, particles) = simulate(st.1, seconds: st.2, variant: st.3, rig: rig,
                                                 timer: st.1 == .timer ? { t in timer.cue(now: t, style: .alarm) } : nil)
                rig.draw(pose: pose, particles: particles, in: ctx, origin: CGPoint(x: ox + CGFloat(cell) / 2, y: oy + 22), scale: 0.95)
                ((c == 0 ? "\(id.displayName) · \(st.0)" : st.0) as NSString).draw(at: NSPoint(x: ox + 6, y: oy + 4),
                    withAttributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: NSColor.darkGray])
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        return write(ctx, to: path) ? 0 : 1
    }

    /// Every snack, then several companions through a snack (catch, bites, chewing, tummy pat) and a refusal.
    static func foodSheet(to path: String) -> Int32 {
        let cast: [(CharacterID, FoodKind)] = [(.sprig, .strawberry), (.rabbit, .carrot), (.squirrel, .acorn), (.elephant, .banana),
                                               (.fluffyBalls, .grapes), (.fish, .peanut), (.lemur, .watermelon), (.owl, .broccoli)]
        let times: [(String, Double, Bool)] = [("catch", 0.45, false), ("bite", 1.02, false), ("chew", 1.5, false), ("bite 3", 2.62, false),
                                                ("pat", 3.8, false), ("full: no thanks", 1.3, true)]
        let cell = 170, cols = max(times.count, 6), rows = cast.count + 2
        let ctx = makeContext(cell * cols, cell * rows)
        ctx.setFillColor(CGColor(srgbRed: 0.93, green: 0.94, blue: 0.96, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: cell * cols, height: cell * rows))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        let label: (String, CGFloat, CGFloat) -> Void = { s, x, y in
            (s as NSString).draw(at: NSPoint(x: x + 6, y: y + 4), withAttributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: NSColor.darkGray])
        }
        for (i, f) in FoodKind.allCases.enumerated() {
            let ox = CGFloat(i % 6 * cell), oy = CGFloat((rows - 1 - i / 6) * cell)
            var h = HeldFood(); h.kind = f
            FoodRenderer.draw(h, in: ctx, at: CGPoint(x: ox + CGFloat(cell) / 2, y: oy + CGFloat(cell) / 2), scale: 4)
            label(f.displayName, ox, oy)
        }
        for (r, (id, food)) in cast.enumerated() {
            for (c, tm) in times.enumerated() {
                let ox = CGFloat(c * cell), oy = CGFloat((rows - 3 - r) * cell)
                ctx.setStrokeColor(CGColor(gray: 0.8, alpha: 1)); ctx.stroke(CGRect(x: ox, y: oy, width: CGFloat(cell), height: CGFloat(cell)))
                let rig = CharacterCatalog.make(id)
                let v = EatClip.variant(food, favorite: id.favoriteFoods.contains(food), refuse: tm.2, serial: 0)
                let (pose, particles) = simulate(.eat, seconds: tm.1, variant: v, rig: rig)
                rig.draw(pose: pose, particles: particles, in: ctx, origin: CGPoint(x: ox + CGFloat(cell) / 2, y: oy + 22), scale: 0.95)
                label(c == 0 ? "\(id.displayName) + \(food.displayName)" : tm.0, ox, oy)
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        return write(ctx, to: path) ? 0 : 1
    }

    /// Companions (rows) in each mode: Sleep Focus (lying down), Do Not Disturb (headphones),
    /// Work (laptop), Reading / Locked In (book).
    static func modeSheet(to path: String, ids: [CharacterID]) -> Int32 {
        let modes: [(String, BuddyState, Int, Double, Bool)] = [("sleep mode", .sleep, 1, 4, false), ("headphones", .idle, 0, 2.2, true),
                                                               ("work", .work, 0, 2.4, false), ("locked in", .study, 0, 2.0, false), ("page turn", .study, 0, 8.6, false)]
        let cell = 170, cols = modes.count, rows = ids.count
        let ctx = makeContext(cell * cols, cell * rows)
        ctx.setFillColor(CGColor(srgbRed: 0.93, green: 0.94, blue: 0.96, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: cell * cols, height: cell * rows))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        for (r, id) in ids.enumerated() {
            for (c, m) in modes.enumerated() {
                let ox = CGFloat(c * cell), oy = CGFloat((rows - 1 - r) * cell)
                ctx.setStrokeColor(CGColor(gray: 0.8, alpha: 1)); ctx.stroke(CGRect(x: ox, y: oy, width: CGFloat(cell), height: CGFloat(cell)))
                let rig = CharacterCatalog.make(id)
                let (pose, particles) = simulate(m.1, seconds: m.3, variant: m.2, rig: rig, headphones: m.4)
                rig.draw(pose: pose, particles: particles, in: ctx, origin: CGPoint(x: ox + CGFloat(cell) / 2, y: oy + 22), scale: 0.95)
                ((c == 0 ? "\(id.displayName) · \(m.0)" : m.0) as NSString).draw(at: NSPoint(x: ox + 6, y: oy + 4),
                    withAttributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: NSColor.darkGray])
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        return write(ctx, to: path) ? 0 : 1
    }

    /// Every hat, worn by one companion (or by a different companion each, for variety).
    static func hatSheet(to path: String, on who: CharacterID?) -> Int32 {
        let hats = Hats.all, cell = 150, cols = 8, rows = (hats.count + cols - 1) / cols
        let ctx = makeContext(cell * cols, cell * rows)
        ctx.setFillColor(CGColor(srgbRed: 0.93, green: 0.94, blue: 0.96, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: cell * cols, height: cell * rows))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        let cast = CharacterID.allCases.filter { $0 != .fluffyBalls }
        for (i, hat) in hats.enumerated() {
            let ox = CGFloat(i % cols * cell), oy = CGFloat((rows - 1 - i / cols) * cell)
            let id = who ?? cast[i % cast.count]
            let rig = CharacterCatalog.make(id)
            let (pose, _) = simulate(.idle, seconds: 1.2, rig: rig, hat: hat.id)
            rig.draw(pose: pose, particles: [], in: ctx, origin: CGPoint(x: ox + CGFloat(cell) / 2, y: oy + 18), scale: 0.95)
            (hat.name as NSString).draw(at: NSPoint(x: ox + 5, y: oy + 3), withAttributes: [.font: NSFont.systemFont(ofSize: 10, weight: .medium), .foregroundColor: NSColor.darkGray])
        }
        NSGraphicsContext.restoreGraphicsState()
        return write(ctx, to: path) ? 0 : 1
    }

    static func sequence(_ state: BuddyState, dir: String) -> Int32 {
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let renderer = SprigRenderer()
        for f in 0..<24 {
            let t = Double(f) * 0.125
            let (pose, particles) = simulate(state, seconds: t)
            let ctx = makeContext(260, 240)
            renderer.draw(pose: pose, particles: particles, in: ctx, origin: CGPoint(x: 130, y: 20), scale: 1.6)
            _ = write(ctx, to: "\(dir)/\(state.rawValue)-\(String(format: "%02d", f)).png")
        }
        return 0
    }

    static func icon(to path: String, pixels: Int) -> Int32 {
        let ctx = makeContext(pixels, pixels)
        let s = CGFloat(pixels)
        // Rounded-square backdrop in a soft mint, macOS icon proportions.
        let inset = s * 0.1
        let rect = CGRect(x: inset, y: inset, width: s - 2 * inset, height: s - 2 * inset)
        let bg = CGPath(roundedRect: rect, cornerWidth: rect.width * 0.22, cornerHeight: rect.width * 0.22, transform: nil)
        ctx.addPath(bg)
        ctx.setFillColor(CGColor(srgbRed: 0.85, green: 0.94, blue: 0.88, alpha: 1))
        ctx.fillPath()
        var pose = Pose()
        pose.eyeHappy = 0
        pose.mouthSmile = 0.7
        pose.armLAngle = 0.5
        pose.armRAngle = 2.3
        pose.armRBend = 0.2
        pose.headTilt = 0.08
        pose.pupilY = 0.2
        SprigRenderer().draw(pose: pose, particles: [], in: ctx,
                             origin: CGPoint(x: s / 2, y: inset + s * 0.1), scale: rect.height * 0.68 / 104)
        return write(ctx, to: path) ? 0 : 1
    }
}
