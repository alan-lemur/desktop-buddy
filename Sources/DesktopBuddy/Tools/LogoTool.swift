import AppKit
import BuddyCore

/// `--render-logo <dir>`: renders the brand marks from the same character code the app uses.
///   logo-mark.png               square mark: a little screen with Sprig living in its corner
///   logo-horizontal.png         mark + wordmark, for light backgrounds
///   logo-horizontal-dark.png    mark + wordmark, for dark backgrounds
///   logo-banner.png             all five companions with the wordmark (README / social)
enum LogoTool {
    // Palette pulled from the characters.
    static let ink = CGColor(srgbRed: 0.294, green: 0.176, blue: 0.157, alpha: 1)      // Sprig's outline
    static let mint = CGColor(srgbRed: 0.863, green: 0.941, blue: 0.886, alpha: 1)     // stage green
    static let mintDeep = CGColor(srgbRed: 0.769, green: 0.875, blue: 0.800, alpha: 1)
    static let apricot = NSColor(srgbRed: 0.878, green: 0.541, blue: 0.271, alpha: 1)
    static let dots = [(0.965, 0.890, 0.800), (0.953, 0.647, 0.561), (0.667, 0.769, 0.922)]   // Mochi, Puff, Bun

    static func run(_ args: [String]) -> Int32 {
        guard let i = args.firstIndex(of: "--render-logo"), i + 1 < args.count else { return 2 }
        let dir = args[i + 1]
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        var ok = true
        ok = write(mark(1024), "\(dir)/logo-mark.png") && ok
        ok = write(horizontal(dark: false), "\(dir)/logo-horizontal.png") && ok
        ok = write(horizontal(dark: true), "\(dir)/logo-horizontal-dark.png") && ok
        ok = write(banner(), "\(dir)/logo-banner.png") && ok
        return ok ? 0 : 1
    }

    static func write(_ ctx: CGContext, _ path: String) -> Bool { RenderTool.write(ctx, to: path) }

    /// Settles a rig's secondary motion on a hand-posed frame.
    static func settle(_ rig: CharacterRig, _ pose: Pose, state: BuddyState = .idle, seconds: Double = 1.5) -> Pose {
        var info = RigInfo()
        info.state = state; info.roomLeft = 70; info.roomRight = 70; info.anchorX = 0
        var shown = pose, t = 0.0
        while t < seconds { info.elapsed = t; shown = rig.update(dt: 1.0 / 60, pose: pose, info: info); t += 1.0 / 60 }
        return shown
    }

    static func wavingSprig() -> Pose {
        var p = Pose()
        p.sit = 1; p.legLAngle = 0.22; p.legRAngle = -0.12
        p.armRAngle = 2.45; p.armRBend = 0.15; p.armLAngle = 0.55; p.armLBend = 0.25
        p.mouthSmile = 0.85; p.mouthOpen = 0.22; p.blush = 0.55
        p.headTilt = 0.12; p.turn = -0.18; p.pupilX = -0.35; p.pupilY = 0.1; p.lean = -0.04
        return p
    }

    /// The mark: a rounded screen on a little stand, window dots in the Fluffy Balls'
    /// colours, and Sprig sitting in the bottom corner, waving.
    static func drawMark(_ ctx: CGContext, x: CGFloat, y: CGFloat, size s: CGFloat) {
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.translateBy(x: x, y: y); ctx.scaleBy(x: s / 1024, y: s / 1024)
        let lw: CGFloat = 30
        ctx.setLineJoin(.round); ctx.setLineCap(.round)
        // Stand
        let stand = CGMutablePath()
        stand.move(to: CGPoint(x: 452, y: 236)); stand.addLine(to: CGPoint(x: 572, y: 236))
        stand.addLine(to: CGPoint(x: 600, y: 150)); stand.addLine(to: CGPoint(x: 424, y: 150)); stand.closeSubpath()
        ctx.addPath(stand); ctx.setFillColor(mintDeep); ctx.fillPath()
        ctx.addPath(stand); ctx.setStrokeColor(ink); ctx.setLineWidth(lw); ctx.strokePath()
        let base = CGPath(roundedRect: CGRect(x: 330, y: 112, width: 364, height: 52), cornerWidth: 26, cornerHeight: 26, transform: nil)
        ctx.addPath(base); ctx.setFillColor(mintDeep); ctx.fillPath()
        ctx.addPath(base); ctx.setLineWidth(lw); ctx.strokePath()
        // Screen
        let screen = CGPath(roundedRect: CGRect(x: 96, y: 236, width: 832, height: 592), cornerWidth: 110, cornerHeight: 110, transform: nil)
        ctx.addPath(screen); ctx.setFillColor(mint); ctx.fillPath()
        // Window dots
        for (i, c) in dots.enumerated() {
            let r: CGFloat = 26, cx: CGFloat = 214 + CGFloat(i) * 78, cy: CGFloat = 716
            let dot = CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r), transform: nil)
            ctx.addPath(dot); ctx.setFillColor(CGColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)); ctx.fillPath()
            ctx.addPath(dot); ctx.setStrokeColor(ink); ctx.setLineWidth(12); ctx.strokePath()
        }
        // Sprig in the corner, slightly overlapping the bezel so he reads as "living there".
        let rig = SprigRig(), pose = settle(rig, wavingSprig(), state: .sit)
        ctx.saveGState()
        ctx.addPath(CGPath(rect: CGRect(x: 0, y: 236 + lw / 2, width: 1024, height: 900), transform: nil)); ctx.clip()
        rig.draw(pose: pose, particles: [], in: ctx, origin: CGPoint(x: 672, y: 236 + lw / 2 - 2), scale: 4.05)
        ctx.restoreGState()
        ctx.addPath(screen); ctx.setStrokeColor(ink); ctx.setLineWidth(lw); ctx.strokePath()
    }

    static func mark(_ px: Int) -> CGContext {
        let ctx = RenderTool.makeContext(px, px)
        drawMark(ctx, x: 0, y: 0, size: CGFloat(px))
        return ctx
    }

    static func roundedFont(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        return base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? base
    }

    static func wordmark(_ size: CGFloat, dark: Bool) -> NSAttributedString {
        let font = roundedFont(size, .heavy)
        let first = dark ? NSColor(srgbRed: 0.965, green: 0.937, blue: 0.906, alpha: 1) : NSColor(cgColor: ink)!
        let s = NSMutableAttributedString(string: "Desktop ", attributes: [.font: font, .foregroundColor: first, .kern: -size * 0.01])
        s.append(NSAttributedString(string: "Buddy", attributes: [.font: font, .foregroundColor: apricot, .kern: -size * 0.01]))
        return s
    }

    static func horizontal(dark: Bool) -> CGContext {
        let text = wordmark(230, dark: dark), b = text.size()
        let h = 720, w = Int(700 + b.width + 70)    // canvas fits the wordmark
        let ctx = RenderTool.makeContext(w, h)
        drawMark(ctx, x: 10, y: 20, size: 680)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        text.draw(at: NSPoint(x: 700, y: (CGFloat(h) - b.height) / 2 + 6))
        NSGraphicsContext.restoreGraphicsState()
        return ctx
    }

    static func banner() -> CGContext {
        let w = 2400, h = 960
        let ctx = RenderTool.makeContext(w, h)
        // Soft stage with a floor, like the web version.
        let card = CGPath(roundedRect: CGRect(x: 0, y: 0, width: w, height: h), cornerWidth: 80, cornerHeight: 80, transform: nil)
        ctx.addPath(card); ctx.setFillColor(mint); ctx.fillPath()
        ctx.saveGState(); ctx.addPath(card); ctx.clip()
        ctx.setFillColor(mintDeep); ctx.fill(CGRect(x: 0, y: 0, width: w, height: 150)); ctx.restoreGState()
        // The companions, each in a characteristic pose.
        var cast: [(CharacterID, Pose, BuddyState, CGFloat, CGFloat)] = []
        var sprig = Pose(); sprig.armRAngle = 2.4; sprig.armRBend = 0.15; sprig.mouthSmile = 0.85; sprig.mouthOpen = 0.2; sprig.blush = 0.5; sprig.headTilt = 0.08
        var alpaca = Pose(); alpaca.headTilt = -0.1; alpaca.mouthSmile = 0.7; alpaca.blush = 0.4; alpaca.pupilX = 0.3
        var balls = Pose(); balls.mouthSmile = 0.6
        var lemur = Pose(); lemur.armLAngle = 2.3; lemur.armLBend = 0.2; lemur.eyeWide = 0.2; lemur.mouthSmile = 0.7; lemur.headTilt = -0.12
        var fox = Pose(); fox.eyeHappy = 1; fox.headTilt = 0.15; fox.mouthSmile = 0.7; fox.blush = 0.6
        cast = [(.alpaca, alpaca, .idle, 330, 3.7), (.lemur, lemur, .idle, 770, 3.7), (.sprig, sprig, .idle, 1200, 4.0),
                (.snowFox, fox, .idle, 1630, 3.7), (.fluffyBalls, balls, .sit, 2070, 3.2)]
        for (id, pose, state, x, scale) in cast {
            let rig = CharacterCatalog.make(id)
            let shown = settle(rig, pose, state: state, seconds: id == .fluffyBalls ? 5 : 1.5)
            rig.draw(pose: shown, particles: [], in: ctx, origin: CGPoint(x: x, y: 112), scale: scale)
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        let text = wordmark(190, dark: false), b = text.size()
        text.draw(at: NSPoint(x: (CGFloat(w) - b.width) / 2, y: CGFloat(h) - b.height - 40))
        NSGraphicsContext.restoreGraphicsState()
        return ctx
    }
}
