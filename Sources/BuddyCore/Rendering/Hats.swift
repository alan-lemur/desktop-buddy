import CoreGraphics
import Foundation

/// A hat a companion can wear. The shapes live in `HatData` (shared with the web version).
public struct Hat: Sendable {
    public let id: String
    public let name: String
    public let group: String
    /// Where the wearer's sprout pokes out of the hat; nil when the hat leaves it uncovered.
    let sprout: (Double, Double)?
    let parts: [[HatValue]]
}

enum HatValue: Sendable {
    case s(String), n(Double), none
    var str: String { if case let .s(v) = self { return v } else { return "" } }
    var num: Double { if case let .n(v) = self { return v } else { return 0 } }
}

public enum Hats {
    /// Every hat, in menu order.
    public static let all: [Hat] = {
        guard let arr = try? JSONSerialization.jsonObject(with: Data(HatData.json.utf8)) as? [[String: Any]] else { return [] }
        return arr.compactMap { d in
            guard let id = d["id"] as? String, let name = d["name"] as? String, let group = d["group"] as? String,
                  let parts = d["parts"] as? [[Any]] else { return nil }
            let sp = (d["sprout"] as? [NSNumber]).map { ($0[0].doubleValue, $0[1].doubleValue) }
            let ps = parts.map { $0.map { v -> HatValue in
                if let s = v as? String { return .s(s) }
                if let n = v as? NSNumber { return .n(n.doubleValue) }
                return .none
            } }
            return Hat(id: id, name: name, group: group, sprout: sp, parts: ps)
        }
    }()

    /// Menu groups, in order.
    public static var groups: [String] { all.reduce(into: [String]()) { if !$0.contains($1.group) { $0.append($1.group) } } }

    public static func find(_ id: String?) -> Hat? { id.flatMap { i in all.first { $0.id == i } } }

    /// True when the hat covers the wearer's own sprout (the hat then grows its own).
    public static func coversSprout(_ hat: Hat?) -> Bool { hat?.sprout != nil }

    static let ink = CGColor.hex("4b2d28")

    /// Draws `hat` in a head's frame: the head is `halfWidth` wide each side of x = 0
    /// with its top at y = `top`.
    public static func draw(_ hat: Hat?, in ctx: CGContext, halfWidth w: Double, top: Double, sprout bend: Double = 0, alpha: Double = 1) {
        guard let hat, alpha > 0.01 else { return }
        ctx.saveGState(); defer { ctx.restoreGState() }
        ctx.setAlpha(CGFloat(clamp(alpha, 0, 1)))
        ctx.translateBy(x: 0, y: top); let k = w / 21; ctx.scaleBy(x: k, y: k)
        ctx.setLineJoin(.round); ctx.setLineCap(.round)
        var clips = 0
        for p in hat.parts {
            guard let kind = p.first?.str else { continue }
            switch kind {
            case "path":
                let path = parse(p[1].str)
                Kit.fill(ctx, path, color(p[2].str))
                let lw = p.count > 3 ? p[3].num : 1.4
                if lw > 0 { Kit.stroke(ctx, path, ink, lw) }
            case "fill": Kit.fill(ctx, parse(p[1].str), color(p[2].str))
            case "line": Kit.stroke(ctx, parse(p[1].str), color(p[2].str), p[3].num)
            case "ell":
                let cx = p[1].num, cy = p[2].num, rx = p[3].num, ry = p[4].num
                let lw = p.count > 6 ? p[6].num : 1.4, rot = p.count > 7 ? p[7].num : 0
                ctx.saveGState(); ctx.translateBy(x: cx, y: cy); ctx.rotate(by: rot)
                let e = Kit.ellipse(0, 0, rx, ry)
                Kit.fill(ctx, e, color(p[5].str)); if lw > 0 { Kit.stroke(ctx, e, ink, lw) }
                ctx.restoreGState()
            case "clip": ctx.saveGState(); clips += 1; ctx.addPath(parse(p[1].str)); ctx.clip()
            case "unclip": if clips > 0 { ctx.restoreGState(); clips -= 1 }
            default: break
            }
        }
        while clips > 0 { ctx.restoreGState(); clips -= 1 }
        if let s = hat.sprout { Kit.miniSprout(ctx, s.0, s.1 - 1, bend, 0.8) }
    }

    static func color(_ hex: String) -> CGColor {
        let h = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        if h.count == 8, let v = UInt64(h, radix: 16) {
            return CGColor(srgbRed: CGFloat((v >> 24) & 0xFF) / 255, green: CGFloat((v >> 16) & 0xFF) / 255,
                           blue: CGFloat((v >> 8) & 0xFF) / 255, alpha: CGFloat(v & 0xFF) / 255)
        }
        return .hex(h)
    }

    /// A tiny SVG-style path parser: M, L, Q, C and Z with absolute coordinates.
    static func parse(_ d: String) -> CGPath {
        let p = CGMutablePath()
        let tokens = d.split(whereSeparator: { $0 == " " || $0 == "," })
        var i = 0, cmd: Character = "M"
        func num() -> CGFloat { defer { i += 1 }; return i < tokens.count ? CGFloat(Double(tokens[i]) ?? 0) : 0 }
        while i < tokens.count {
            if let c = tokens[i].first, c.isLetter { cmd = c; i += 1; if cmd == "Z" { p.closeSubpath(); continue } }
            switch cmd {
            case "M": p.move(to: CGPoint(x: num(), y: num())); cmd = "L"
            case "L": p.addLine(to: CGPoint(x: num(), y: num()))
            case "Q": let c = CGPoint(x: num(), y: num()); p.addQuadCurve(to: CGPoint(x: num(), y: num()), control: c)
            case "C": let c1 = CGPoint(x: num(), y: num()), c2 = CGPoint(x: num(), y: num()); p.addCurve(to: CGPoint(x: num(), y: num()), control1: c1, control2: c2)
            default: i += 1
            }
        }
        return p
    }
}
