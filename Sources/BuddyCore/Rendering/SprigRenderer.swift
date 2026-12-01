import CoreGraphics
import Foundation

/// "Sprig": a small apricot gumdrop-shaped creature with big eyes, noodle arms,
/// stubby feet, and a springy two-leaf sprout on top. Pure CoreGraphics vector
/// art, so it stays crisp at any size and costs almost nothing to draw.
public struct SprigRenderer: CharacterRenderer {
    public struct Palette {
        public var body = CGColor(srgbRed: 0.957, green: 0.651, blue: 0.392, alpha: 1)
        public var bodyShade = CGColor(srgbRed: 0.874, green: 0.533, blue: 0.290, alpha: 1)
        public var belly = CGColor(srgbRed: 0.992, green: 0.906, blue: 0.784, alpha: 1)
        public var outline = CGColor(srgbRed: 0.294, green: 0.176, blue: 0.157, alpha: 1)
        public var leaf = CGColor(srgbRed: 0.459, green: 0.765, blue: 0.369, alpha: 1)
        public var leafDark = CGColor(srgbRed: 0.271, green: 0.533, blue: 0.231, alpha: 1)
        public var eyeWhite = CGColor(srgbRed: 1, green: 1, blue: 0.98, alpha: 1)
        public var pupil = CGColor(srgbRed: 0.168, green: 0.106, blue: 0.090, alpha: 1)
        public var blush = CGColor(srgbRed: 0.949, green: 0.435, blue: 0.435, alpha: 1)
        public var mouth = CGColor(srgbRed: 0.478, green: 0.180, blue: 0.180, alpha: 1)
        public var tongue = CGColor(srgbRed: 0.937, green: 0.490, blue: 0.510, alpha: 1)
        public var bucketRed = CGColor(srgbRed: 0.878, green: 0.290, blue: 0.267, alpha: 1)
        public var bucketWhite = CGColor(srgbRed: 0.996, green: 0.976, blue: 0.945, alpha: 1)
        public var kernel = CGColor(srgbRed: 1.0, green: 0.965, blue: 0.80, alpha: 1)
        public var kernelShade = CGColor(srgbRed: 0.965, green: 0.827, blue: 0.396, alpha: 1)
        public var note = CGColor(srgbRed: 0.40, green: 0.30, blue: 0.62, alpha: 1)
        public var zee = CGColor(srgbRed: 0.36, green: 0.47, blue: 0.68, alpha: 1)
        public var heart = CGColor(srgbRed: 0.949, green: 0.380, blue: 0.478, alpha: 1)
        public var bang = CGColor(srgbRed: 0.910, green: 0.376, blue: 0.235, alpha: 1)
        public var sparkle = CGColor(srgbRed: 0.98, green: 0.80, blue: 0.30, alpha: 1)
        public init() {}
    }

    public var palette = Palette()
    public let unitHeight = 104.0
    private let lineW: CGFloat = 1.8

    public init() {}

    // MARK: Geometry (pose units)

    private static let hipY = 12.0
    private static let sitDrop = 9.0
    private static let faceY = 58.0
    private static let sproutBase = 87.0
    /// The hat he's wearing, if any.
    public var hat: Hat?
    private static let armLength = 23.0

    public func hitTest(_ point: Vec2, pose: Pose) -> Bool {
        let cx = pose.rootX
        let cy = pose.rootY - Self.sitDrop * pose.sit + 46
        let dx = (point.x - cx) / 40, dy = (point.y - cy) / 50
        return dx * dx + dy * dy <= 1
    }

    // MARK: Drawing

    public func draw(pose: Pose, particles: [Particle], in ctx: CGContext, origin: CGPoint, scale: CGFloat) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: origin.x, y: origin.y)
        ctx.scaleBy(x: scale, y: scale)
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)

        drawShadow(pose, ctx)

        ctx.saveGState()
        ctx.translateBy(x: pose.rootX, y: pose.rootY)
        // Asleep in Sleep mode: tipped over onto his side, sprout drooping to the floor.
        if pose.lie > 0.001 {
            let L = clamp(pose.lie, 0, 1)
            ctx.translateBy(x: 46.8 * L, y: 23.8 * L); ctx.rotate(by: 1.35 * L)
        }
        let spinC = cos(2 * .pi * pose.spin)
        let facingBack = spinC < 0
        ctx.scaleBy(x: CGFloat(max(abs(spinC), 0.12)), y: 1)

        drawLegs(pose, ctx)

        // Upper body frame: sit drop, lean about the hips, squash & stretch.
        ctx.saveGState()
        let bodyDY = -Self.sitDrop * pose.sit
        ctx.translateBy(x: 0, y: bodyDY)
        ctx.translateBy(x: 0, y: Self.hipY)
        ctx.rotate(by: -pose.lean)
        ctx.translateBy(x: 0, y: -Self.hipY)
        ctx.translateBy(x: 0, y: 10)
        ctx.scaleBy(x: 1 - pose.stretch * 0.5, y: 1 + pose.stretch)
        ctx.translateBy(x: 0, y: -10)

        // Arms swung outward go behind the body; arms across the front go in front.
        let lFront = pose.armLAngle < -0.15 || pose.armLAngle > 2.0
        let rFront = pose.armRAngle < -0.15 || pose.armRAngle > 2.0
        if !lFront { drawArm(side: -1, angle: pose.armLAngle, bend: pose.armLBend, front: false, ctx) }
        if !rFront { drawArm(side: 1, angle: pose.armRAngle, bend: pose.armRBend, front: false, ctx) }
        if !Hats.coversSprout(hat) { drawSprout(pose, ctx) }
        drawBody(pose, facingBack: facingBack, ctx)
        if !facingBack {
            drawFace(pose, ctx)
            if pose.prop == .popcorn, pose.propAmount > 0.01 { drawBucket(alpha: pose.propAmount, ctx) }
            if pose.prop == .clock { ClockRenderer.draw(pose.clock, in: ctx, at: CGPoint(x: 0, y: 29), scale: 1.3, alpha: pose.propAmount) }
            if pose.prop == .book { Props.book(ctx, at: CGPoint(x: 0, y: 32), scale: 1.3, turn: pose.propPhase, alpha: pose.propAmount) }
            if hat != nil || pose.headphones > 0.01 {
                ctx.saveGState(); ctx.translateBy(x: pose.turn * 7, y: 58 - pose.headNod * 5); ctx.rotate(by: -pose.headTilt)
                Hats.draw(hat, in: ctx, halfWidth: 27, top: 27, sprout: pose.sproutBend + pose.headTilt * 0.6)
                Props.headphones(ctx, halfWidth: 32, cupY: -2, top: 31, alpha: pose.headphones, scale: 1.25)
                ctx.restoreGState()
            }
        }
        if lFront { drawArm(side: -1, angle: pose.armLAngle, bend: pose.armLBend, front: true, ctx) }
        if rFront { drawArm(side: 1, angle: pose.armRAngle, bend: pose.armRBend, front: true, ctx) }
        if !facingBack, pose.prop == .laptop { Props.laptop(ctx, at: CGPoint(x: 0, y: 21), scale: 1.3, alpha: pose.propAmount) }
        if !facingBack, pose.prop == .food {
            FoodRenderer.draw(pose.food, in: ctx, at: CGPoint(x: 0, y: lerp(27, 44, pose.food.lift)), scale: 1.25, alpha: pose.propAmount)
        }
        ctx.restoreGState()
        ctx.restoreGState()

        for p in particles { drawParticle(p, ctx) }
    }

    private func drawShadow(_ pose: Pose, _ ctx: CGContext) {
        let air = min(max(pose.rootY, 0) / 30, 0.5)
        let w = 46 * (1 - air) * (1 + 0.15 * pose.sit)
        ctx.setFillColor(CGColor(gray: 0, alpha: 0.13 * (1 - air)))
        ctx.fillEllipse(in: CGRect(x: pose.rootX - w / 2, y: -1, width: w, height: 5))
    }

    private func drawLegs(_ pose: Pose, _ ctx: CGContext) {
        for side in [-1.0, 1.0] {
            let a = side < 0 ? pose.legLAngle : pose.legRAngle
            let lift = side < 0 ? pose.legLLift : pose.legRLift
            let hipStand = Vec2(side * 11, 14), hipSit = Vec2(side * 13, 6)
            let footStand = Vec2(side * (11 + sin(a) * 13), 3.5 + lift)
            let footSit = Vec2(side * (21 + a * 6), 3 + max(-2, a * 9) + lift)
            let hip = Vec2.lerp(hipStand, hipSit, pose.sit)
            let foot = Vec2.lerp(footStand, footSit, pose.sit)
            let path = CGMutablePath()
            path.move(to: CGPoint(x: hip.x, y: hip.y))
            path.addLine(to: CGPoint(x: foot.x, y: foot.y))
            strokeLimb(path, width: 8.5, color: palette.bodyShade, ctx)
            let fw = lerp(14, 12, pose.sit), fh = lerp(8, 10, pose.sit)
            let footRect = CGRect(x: foot.x - fw / 2 + side * 1.5, y: foot.y - fh / 2, width: fw, height: fh)
            fillStroke(CGPath(ellipseIn: footRect, transform: nil), palette.bodyShade, ctx)
        }
    }

    private func bodyPath() -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: 10))
        p.addCurve(to: CGPoint(x: 34, y: 26), control1: CGPoint(x: 23, y: 10), control2: CGPoint(x: 34, y: 14))
        p.addCurve(to: CGPoint(x: 22, y: 78), control1: CGPoint(x: 35, y: 46), control2: CGPoint(x: 29, y: 68))
        p.addCurve(to: CGPoint(x: 0, y: 87), control1: CGPoint(x: 16, y: 85), control2: CGPoint(x: 8, y: 87))
        p.addCurve(to: CGPoint(x: -22, y: 78), control1: CGPoint(x: -8, y: 87), control2: CGPoint(x: -16, y: 85))
        p.addCurve(to: CGPoint(x: -34, y: 26), control1: CGPoint(x: -29, y: 68), control2: CGPoint(x: -35, y: 46))
        p.addCurve(to: CGPoint(x: 0, y: 10), control1: CGPoint(x: -34, y: 14), control2: CGPoint(x: -23, y: 10))
        p.closeSubpath()
        return p
    }

    private func drawBody(_ pose: Pose, facingBack: Bool, _ ctx: CGContext) {
        let body = bodyPath()
        ctx.addPath(body)
        ctx.setFillColor(palette.body)
        ctx.fillPath()
        // Soft shading on the lower side for volume.
        ctx.saveGState()
        ctx.addPath(body)
        ctx.clip()
        ctx.setFillColor(palette.bodyShade.copy(alpha: 0.35)!)
        ctx.fillEllipse(in: CGRect(x: -40 + pose.turn * 4, y: -2, width: 80, height: 22))
        if !facingBack {
            let bx = pose.turn * 6
            ctx.setFillColor(palette.belly)
            ctx.fillEllipse(in: CGRect(x: bx - 19, y: 13, width: 38, height: 28))
        } else {
            ctx.setFillColor(palette.bodyShade.copy(alpha: 0.5)!)
            ctx.fillEllipse(in: CGRect(x: -3, y: 22, width: 6, height: 5))
        }
        ctx.restoreGState()
        ctx.addPath(body)
        ctx.setStrokeColor(palette.outline)
        ctx.setLineWidth(lineW)
        ctx.strokePath()
    }

    private func drawArm(side: Double, angle: Double, bend: Double, front: Bool, _ ctx: CGContext) {
        // Raised arms pivot a little higher so a stretch actually reaches up.
        let shoulder = Vec2(side * (front ? 25 : 27), 44 + 6 * ramp(angle, 1.4, 2.6))
        let dir = Vec2(side * sin(angle), -cos(angle))
        let reach = Self.armLength * (1 - 0.15 * min(abs(bend), 1))
        let hand = shoulder + dir * reach
        let mid = (shoulder + hand) * 0.5
        let perp = Vec2(-dir.y, dir.x) * side
        let ctrl = mid + perp * (bend * 9)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: shoulder.x, y: shoulder.y))
        path.addQuadCurve(to: CGPoint(x: hand.x, y: hand.y), control: CGPoint(x: ctrl.x, y: ctrl.y))
        strokeLimb(path, width: 6.5, color: palette.body, ctx)
        let r = 4.6
        fillStroke(CGPath(ellipseIn: CGRect(x: hand.x - r, y: hand.y - r, width: 2 * r, height: 2 * r), transform: nil),
                   palette.body, ctx)
    }

    private func drawSprout(_ pose: Pose, _ ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: pose.turn * 3, y: Self.sproutBase)
        ctx.rotate(by: -(pose.sproutBend + pose.headTilt * 0.6))
        let stem = CGMutablePath()
        stem.move(to: .zero)
        stem.addQuadCurve(to: CGPoint(x: 1, y: 14), control: CGPoint(x: -3, y: 7))
        ctx.addPath(stem)
        ctx.setStrokeColor(palette.leafDark)
        ctx.setLineWidth(2.6)
        ctx.strokePath()
        for (rot, len) in [(0.95, 11.0), (-0.75, 9.5)] {
            ctx.saveGState()
            ctx.translateBy(x: 1, y: 14)
            ctx.rotate(by: CGFloat(rot))
            let leaf = CGMutablePath()
            leaf.move(to: .zero)
            leaf.addQuadCurve(to: CGPoint(x: 0, y: len), control: CGPoint(x: -len * 0.45, y: len * 0.5))
            leaf.addQuadCurve(to: .zero, control: CGPoint(x: len * 0.45, y: len * 0.5))
            leaf.closeSubpath()
            ctx.addPath(leaf)
            ctx.setFillColor(palette.leaf)
            ctx.fillPath()
            ctx.addPath(leaf)
            ctx.setStrokeColor(palette.leafDark)
            ctx.setLineWidth(1.3)
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    private func drawFace(_ pose: Pose, _ ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: pose.turn * 7, y: Self.faceY - pose.headNod * 5)
        ctx.rotate(by: -pose.headTilt)

        // Cheeks
        let blushA = 0.22 + 0.5 * clamp(pose.blush, 0, 1)
        ctx.setFillColor(palette.blush.copy(alpha: blushA)!)
        for s in [-1.0, 1.0] {
            ctx.fillEllipse(in: CGRect(x: s * 17 - 3.5 + pose.turn * 1.5, y: -9, width: 7, height: 4))
        }
        for s in [-1.0, 1.0] { drawEye(side: s, pose, ctx) }
        drawMouth(pose, ctx)
    }

    private func drawEye(side s: Double, _ pose: Pose, _ ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        let wide = clamp(pose.eyeWide, 0, 1)
        let far = max(0, -s * pose.turn)       // eye on the side turning away gets narrower
        let w = 10.5 * (1 + 0.25 * wide) * (1 - 0.3 * far)
        let h = 13.5 * (1 + 0.22 * wide)
        ctx.translateBy(x: s * 11.5 + pose.turn * 1.5, y: 3)
        let open = clamp(pose.eyeOpen, 0, 1)
        ctx.setStrokeColor(palette.outline)
        ctx.setLineWidth(2.2)

        if pose.eyeHappy > 0.5 {
            let arc = CGMutablePath()
            arc.move(to: CGPoint(x: -w / 2, y: -1.5))
            arc.addQuadCurve(to: CGPoint(x: w / 2, y: -1.5), control: CGPoint(x: 0, y: 6.5))
            ctx.addPath(arc)
            ctx.strokePath()
            return
        }
        if open < 0.12 {
            let arc = CGMutablePath()
            arc.move(to: CGPoint(x: -w / 2, y: 0))
            arc.addQuadCurve(to: CGPoint(x: w / 2, y: 0), control: CGPoint(x: 0, y: -4))
            ctx.addPath(arc)
            ctx.strokePath()
            return
        }
        let rect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        ctx.setFillColor(palette.eyeWhite)
        ctx.fillEllipse(in: rect)
        ctx.saveGState()
        ctx.addEllipse(in: rect)
        ctx.clip()
        let pr = 4.7 * (1 - 0.22 * wide)
        let px = pose.pupilX * 2.6 * (1 - 0.3 * far), py = pose.pupilY * 3.2 - 0.8
        ctx.setFillColor(palette.pupil)
        ctx.fillEllipse(in: CGRect(x: px - pr, y: py - pr, width: 2 * pr, height: 2 * pr))
        ctx.setFillColor(palette.eyeWhite)
        ctx.fillEllipse(in: CGRect(x: px + 0.6, y: py + 1.2, width: 2.8, height: 2.8))
        // Happy squint: lower lid rises a bit.
        if pose.eyeHappy > 0.01 {
            ctx.setFillColor(palette.body)
            let lh = h * 0.5 * pose.eyeHappy
            ctx.fill(CGRect(x: -w, y: -h / 2 - 1, width: 2 * w, height: lh + 1))
        }
        // Upper lid.
        if open < 0.999 {
            let lidH = h * (1 - open)
            ctx.setFillColor(palette.body)
            ctx.fill(CGRect(x: -w, y: h / 2 - lidH, width: 2 * w, height: lidH + 1))
            ctx.setLineWidth(1.6)
            ctx.move(to: CGPoint(x: -w / 2, y: h / 2 - lidH))
            ctx.addLine(to: CGPoint(x: w / 2, y: h / 2 - lidH))
            ctx.strokePath()
        }
        ctx.restoreGState()
        ctx.setLineWidth(lineW)
        ctx.strokeEllipse(in: rect)
    }

    private func drawMouth(_ pose: Pose, _ ctx: CGContext) {
        let s = clamp(pose.mouthSmile, -1, 1)
        let o = clamp(pose.mouthOpen, 0, 1)
        let y = -9.0
        ctx.setStrokeColor(palette.outline)
        if o < 0.06 {
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -4.5, y: y))
            p.addQuadCurve(to: CGPoint(x: 4.5, y: y), control: CGPoint(x: 0, y: y - s * 5))
            ctx.addPath(p)
            ctx.setLineWidth(1.9)
            ctx.strokePath()
            return
        }
        let w = 3.8 + 1.8 * o + max(0, s) * 1.2
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -w, y: y))
        p.addQuadCurve(to: CGPoint(x: w, y: y), control: CGPoint(x: 0, y: y - s * 2.5))
        p.addQuadCurve(to: CGPoint(x: -w, y: y), control: CGPoint(x: 0, y: y - 2 - o * 13 - max(0, s) * 2))
        p.closeSubpath()
        ctx.saveGState()
        ctx.addPath(p)
        ctx.setFillColor(palette.mouth)
        ctx.fillPath()
        ctx.addPath(p)
        ctx.clip()
        ctx.setFillColor(palette.tongue)
        ctx.fillEllipse(in: CGRect(x: -w * 0.6, y: y - 2 - o * 8.5, width: w * 1.2, height: 4 + o * 2))
        ctx.restoreGState()
        ctx.addPath(p)
        ctx.setLineWidth(1.6)
        ctx.strokePath()
    }

    func drawBucket(alpha: Double, _ ctx: CGContext) {
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setAlpha(CGFloat(clamp(alpha, 0, 1)))
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        let cx = -3.0, top = 37.0, bottom = 13.0
        let bucket = CGMutablePath()
        bucket.move(to: CGPoint(x: cx - 14, y: top))
        bucket.addLine(to: CGPoint(x: cx + 14, y: top))
        bucket.addLine(to: CGPoint(x: cx + 10.5, y: bottom))
        bucket.addLine(to: CGPoint(x: cx - 10.5, y: bottom))
        bucket.closeSubpath()

        // Popcorn heap above the rim.
        let kernels: [(Double, Double, Double)] = [(-11, 39, 4.2), (-5, 42, 4.6), (2, 41, 4.4), (8, 38.5, 4.0),
                                                    (-8, 36.5, 3.8), (5, 36, 3.8), (-1, 37, 4.2)]
        for (x, y, r) in kernels {
            let rect = CGRect(x: cx + x - r, y: y - r, width: 2 * r, height: 2 * r)
            ctx.setFillColor(palette.kernel)
            ctx.fillEllipse(in: rect)
            ctx.setFillColor(palette.kernelShade)
            ctx.fillEllipse(in: CGRect(x: rect.minX + r * 0.9, y: rect.minY + r * 0.2, width: r * 0.8, height: r * 0.7))
            ctx.setStrokeColor(palette.outline.copy(alpha: 0.7)!)
            ctx.setLineWidth(1.0)
            ctx.strokeEllipse(in: rect)
        }

        ctx.saveGState()
        ctx.addPath(bucket)
        ctx.clip()
        ctx.setFillColor(palette.bucketWhite)
        ctx.fill(CGRect(x: cx - 16, y: bottom, width: 32, height: top - bottom))
        ctx.setFillColor(palette.bucketRed)
        for i in stride(from: -2, through: 2, by: 2) {
            let x = cx + Double(i) * 5.2
            let stripe = CGMutablePath()
            stripe.move(to: CGPoint(x: x - 2.6, y: top))
            stripe.addLine(to: CGPoint(x: x + 2.6, y: top))
            stripe.addLine(to: CGPoint(x: x * 0.75 + cx * 0.25 + 2.0, y: bottom))
            stripe.addLine(to: CGPoint(x: x * 0.75 + cx * 0.25 - 2.0, y: bottom))
            stripe.closeSubpath()
            ctx.addPath(stripe)
            ctx.fillPath()
        }
        ctx.restoreGState()
        ctx.addPath(bucket)
        ctx.setStrokeColor(palette.outline)
        ctx.setLineWidth(lineW)
        ctx.strokePath()
        ctx.endTransparencyLayer()
    }

    // MARK: Particles

    func drawParticle(_ p: Particle, _ ctx: CGContext) {
        let a = p.alpha
        guard a > 0.01 else { return }
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.translateBy(x: p.position.x, y: p.position.y)
        ctx.rotate(by: CGFloat(p.rotation))
        ctx.scaleBy(x: p.scale, y: p.scale)
        ctx.setAlpha(CGFloat(a))
        switch p.kind {
        case .note:
            ctx.setFillColor(palette.note)
            ctx.setStrokeColor(palette.note)
            ctx.saveGState()
            ctx.rotate(by: -0.35)
            ctx.fillEllipse(in: CGRect(x: -3.4, y: -2.4, width: 6.8, height: 4.8))
            ctx.restoreGState()
            ctx.setLineWidth(1.6)
            ctx.move(to: CGPoint(x: 2.8, y: 0.6))
            ctx.addLine(to: CGPoint(x: 2.8, y: 11))
            ctx.addQuadCurve(to: CGPoint(x: 7, y: 5), control: CGPoint(x: 7.5, y: 9))
            ctx.strokePath()
        case .zee:
            ctx.setStrokeColor(palette.zee)
            ctx.setLineWidth(1.9)
            ctx.move(to: CGPoint(x: -3.2, y: 3.2))
            ctx.addLine(to: CGPoint(x: 3.2, y: 3.2))
            ctx.addLine(to: CGPoint(x: -3.2, y: -3.2))
            ctx.addLine(to: CGPoint(x: 3.2, y: -3.2))
            ctx.strokePath()
        case .kernel:
            ctx.setFillColor(palette.kernel)
            ctx.fillEllipse(in: CGRect(x: -2.6, y: -2.6, width: 5.2, height: 5.2))
            ctx.setFillColor(palette.kernelShade)
            ctx.fillEllipse(in: CGRect(x: 0, y: -1.5, width: 2.2, height: 2.2))
        case .heart:
            let h = CGMutablePath()
            h.move(to: CGPoint(x: 0, y: -4))
            h.addCurve(to: CGPoint(x: 0, y: 2.5), control1: CGPoint(x: -7, y: 1), control2: CGPoint(x: -3.5, y: 6.5))
            h.addCurve(to: CGPoint(x: 0, y: -4), control1: CGPoint(x: 3.5, y: 6.5), control2: CGPoint(x: 7, y: 1))
            ctx.addPath(h)
            ctx.setFillColor(palette.heart)
            ctx.fillPath()
        case .bang:
            ctx.setStrokeColor(palette.bang)
            ctx.setFillColor(palette.bang)
            ctx.setLineWidth(3)
            ctx.move(to: CGPoint(x: 0, y: 2.5))
            ctx.addLine(to: CGPoint(x: 0, y: 10))
            ctx.strokePath()
            ctx.fillEllipse(in: CGRect(x: -1.6, y: -2.6, width: 3.2, height: 3.2))
        case .question:
            ctx.setStrokeColor(palette.zee)
            ctx.setFillColor(palette.zee)
            ctx.setLineWidth(2.4)
            ctx.move(to: CGPoint(x: -3.5, y: 8))
            ctx.addQuadCurve(to: CGPoint(x: 0, y: 11.5), control: CGPoint(x: -3.5, y: 11.5))
            ctx.addQuadCurve(to: CGPoint(x: 3.5, y: 8), control: CGPoint(x: 3.5, y: 11.5))
            ctx.addQuadCurve(to: CGPoint(x: 0, y: 4), control: CGPoint(x: 3.5, y: 5.5))
            ctx.addLine(to: CGPoint(x: 0, y: 2.2))
            ctx.strokePath()
            ctx.fillEllipse(in: CGRect(x: -1.5, y: -2.2, width: 3, height: 3))
        case .sparkle:
            let s = CGMutablePath()
            s.move(to: CGPoint(x: 0, y: 4))
            s.addQuadCurve(to: CGPoint(x: 4, y: 0), control: .zero)
            s.addQuadCurve(to: CGPoint(x: 0, y: -4), control: .zero)
            s.addQuadCurve(to: CGPoint(x: -4, y: 0), control: .zero)
            s.addQuadCurve(to: CGPoint(x: 0, y: 4), control: .zero)
            ctx.addPath(s)
            ctx.setFillColor(palette.sparkle)
            ctx.fillPath()
        }
    }

    // MARK: Helpers

    private func strokeLimb(_ path: CGPath, width: CGFloat, color: CGColor, _ ctx: CGContext) {
        ctx.addPath(path)
        ctx.setStrokeColor(palette.outline)
        ctx.setLineWidth(width + 2 * lineW)
        ctx.strokePath()
        ctx.addPath(path)
        ctx.setStrokeColor(color)
        ctx.setLineWidth(width)
        ctx.strokePath()
    }

    private func fillStroke(_ path: CGPath, _ fill: CGColor, _ ctx: CGContext) {
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        ctx.addPath(path)
        ctx.setStrokeColor(palette.outline)
        ctx.setLineWidth(lineW)
        ctx.strokePath()
    }
}
