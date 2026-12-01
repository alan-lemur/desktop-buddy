import CoreGraphics
import Foundation
import Testing
@testable import BuddyCore

@Test func allThirtyNineHatsLoad() {
    #expect(Hats.all.count == 39)
    #expect(Set(Hats.all.map(\.id)).count == 39, "ids are unique")
    #expect(Hats.groups.count == 6)
    for name in ["Baseball cap", "Snapback", "Trucker hat", "Dad hat", "Fitted cap", "Flat cap", "Newsboy cap", "Fedora", "Panama hat",
                 "Cowboy hat", "Bucket hat", "Boonie hat", "Beanie", "Beret", "Bowler hat", "Top hat", "Trilby", "Pork pie hat",
                 "Cloche hat", "Sun hat", "Wide-brim hat", "Sombrero", "Visor", "Straw hat", "Safari hat", "Ushanka", "Aviator hat",
                 "Pilgrim hat", "Graduation cap", "Chef's hat", "Hard hat", "Helmet", "Riding helmet", "Deerstalker", "Fascinator",
                 "Turban", "Fez", "Kufi", "Sailor hat"] {
        #expect(Hats.all.contains { $0.name == name }, "\(name)")
    }
}

@Test func hatShapesAreWellFormed() {
    for h in Hats.all {
        #expect(!h.parts.isEmpty, "\(h.id)")
        for p in h.parts {
            let kind = p.first?.str ?? ""
            #expect(["path", "fill", "line", "ell", "clip", "unclip"].contains(kind), "\(h.id): \(kind)")
            if ["path", "fill", "line", "clip"].contains(kind) {
                let box = Hats.parse(p[1].str).boundingBoxOfPath
                #expect(!box.isNull && box.width < 120 && box.height < 60, "\(h.id) path is sensible")
            }
        }
    }
}

@Test(arguments: CharacterID.allCases)
func everyoneCanWearEveryHat(_ id: CharacterID) {
    let rig = CharacterCatalog.make(id)
    let ctx = CGContext(data: nil, width: 48, height: 48, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    for h in Hats.all {
        var info = RigInfo(); info.hat = h.id
        let p = rig.update(dt: 1.0 / 60, pose: Pose(), info: info)
        rig.draw(pose: p, particles: [], in: ctx, origin: CGPoint(x: 24, y: 2), scale: 0.3)
    }
}
