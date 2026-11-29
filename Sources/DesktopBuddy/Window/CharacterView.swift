import AppKit
import BuddyCore
import QuartzCore

@MainActor
protocol CharacterViewDelegate: AnyObject {
    func characterDragBegan()
    func characterDragged(velocityX: Double)
    func characterDragEnded()
    func characterClicked()
}

/// Draws the current pose and handles direct manipulation (drag to move,
/// click to pet). It has no buttons, text or other UI.
final class CharacterView: NSView {
    /// The selected character. Rigs are swappable at runtime.
    var rig: CharacterRig = SprigRig()
    static let unitHeight = 104.0
    var pose = Pose()
    var particles: [Particle] = []
    var characterHeight: CGFloat = 160
    let groundInset: CGFloat = 4
    weak var delegate: CharacterViewDelegate?

    private var dragStartMouse: NSPoint = .zero
    private var dragStartOrigin: NSPoint = .zero
    private var lastDragPoint: NSPoint = .zero
    private var lastDragTime: TimeInterval = 0
    private var dragVelocity = 0.0
    private(set) var isDragging = false

    /// A few rotating bitmaps: we never draw into a buffer whose image Core Animation
    /// may still be holding, which would force a full copy-on-write every frame.
    private var bitmaps: [CGContext] = []
    private var dirty: [CGRect] = []          // area last drawn into each bitmap (pixels)
    private var nextBitmap = 0

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = .clear
        layer?.contentsGravity = .resize
        layerContentsRedrawPolicy = .never
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override var isOpaque: Bool { false }
    override var isFlipped: Bool { false }

    var scale: CGFloat { characterHeight / CGFloat(Self.unitHeight) }
    var groundOrigin: CGPoint { CGPoint(x: bounds.midX, y: groundInset) }

    /// Character-space point → view point.
    func viewPoint(_ v: Vec2) -> CGPoint {
        CGPoint(x: groundOrigin.x + CGFloat(v.x) * scale, y: groundOrigin.y + CGFloat(v.y) * scale)
    }

    func isOnCharacter(_ p: CGPoint) -> Bool {
        let u = Vec2(Double((p.x - groundOrigin.x) / scale), Double((p.y - groundOrigin.y) / scale))
        return rig.hitTest(u, pose: pose)
    }

    /// Rasterize the current pose into an offscreen bitmap and hand the finished
    /// image to the layer. This is much cheaper than letting Core Animation replay
    /// CoreGraphics drawing commands every frame.
    func render() {
        guard let layer else { return }
        let backing = window?.backingScaleFactor ?? 2
        let w = Int((bounds.width * backing).rounded()), h = Int((bounds.height * backing).rounded())
        guard w > 0, h > 0 else { return }
        // Render in the display's own color space so Core Animation can use the
        // pixels as-is instead of color-converting a copy every frame.
        let space = window?.screen?.colorSpace?.cgColorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        if bitmaps.first.map({ $0.width != w || $0.height != h || $0.colorSpace != space }) ?? true {
            bitmaps = (0..<3).compactMap { _ in
                CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                          bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
            }
            dirty = bitmaps.map { CGRect(x: 0, y: 0, width: $0.width, height: $0.height) }
        }
        guard !bitmaps.isEmpty else { return }
        nextBitmap = (nextBitmap + 1) % bitmaps.count
        let ctx = bitmaps[nextBitmap]
        // Only clear and draw where the character (and its particles) can be.
        let area = contentBounds().applying(CGAffineTransform(scaleX: backing, y: backing))
            .integral.intersection(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.saveGState()
        ctx.clear(dirty[nextBitmap].union(area))
        dirty[nextBitmap] = area
        ctx.clip(to: area)
        ctx.scaleBy(x: backing, y: backing)
        rig.draw(pose: pose, particles: particles, in: ctx, origin: groundOrigin, scale: scale)
        ctx.restoreGState()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.contents = ctx.makeImage()
        layer.contentsScale = backing
        CATransaction.commit()
    }

    /// Generous bounds of everything the renderer may draw for the current pose, in view points.
    private func contentBounds() -> CGRect {
        let b = rig.contentBounds(pose: pose)
        let lo = viewPoint(Vec2(Double(b.minX), Double(b.minY))), hi = viewPoint(Vec2(Double(b.maxX), Double(b.maxY)))
        var r = CGRect(x: lo.x, y: lo.y, width: hi.x - lo.x, height: hi.y - lo.y)
        for p in particles {
            let c = viewPoint(p.position)
            r = r.union(CGRect(x: c.x - 14 * scale, y: c.y - 14 * scale, width: 28 * scale, height: 28 * scale))
        }
        return r.insetBy(dx: -2, dy: -2)
    }

    // MARK: Mouse

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        dragStartMouse = NSEvent.mouseLocation
        dragStartOrigin = window?.frame.origin ?? .zero
        lastDragPoint = dragStartMouse
        lastDragTime = event.timestamp
        dragVelocity = 0
        isDragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        let m = NSEvent.mouseLocation
        if !isDragging, hypot(m.x - dragStartMouse.x, m.y - dragStartMouse.y) > 3 {
            isDragging = true
            delegate?.characterDragBegan()
        }
        guard isDragging, let window else { return }
        window.setFrameOrigin(NSPoint(x: dragStartOrigin.x + m.x - dragStartMouse.x,
                                      y: dragStartOrigin.y + m.y - dragStartMouse.y))
        let dt = max(event.timestamp - lastDragTime, 1.0 / 240)
        let v = Double(m.x - lastDragPoint.x) / dt
        dragVelocity = dragVelocity * 0.7 + v * 0.3
        lastDragPoint = m
        lastDragTime = event.timestamp
        delegate?.characterDragged(velocityX: dragVelocity)
    }

    override func mouseUp(with event: NSEvent) {
        if isDragging {
            isDragging = false
            delegate?.characterDragEnded()
        } else {
            delegate?.characterClicked()
        }
    }
}
