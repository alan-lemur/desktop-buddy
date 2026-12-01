import Foundation

/// The creatures built from `CritterRig`. Each is a recipe of parts plus a bit
/// of personality (how high they hop, how much they sway, how fast they wag).
extension CritterSpec {
    static func of(_ id: CharacterID) -> CritterSpec? {
        var c: CritterSpec
        switch id {
        case .dog:
            c = CritterSpec(fur: "e9b77a", shade: "c98d4f", belly: "fbecd6"); c.accent = "a8703f"
            c.ears = .floppy; c.muzzle = .snout; c.tail = .curl; c.hop = 1.25; c.wagFast = true; c.extras = [.chest]
        case .cat:
            c = CritterSpec(fur: "a3a8b3", shade: "7c8290", belly: "f4f1ee"); c.inner = "f4b6c0"
            c.ears = .pointy; c.muzzle = .cat; c.tail = .thin; c.extras = [.whiskers, .chest]; c.hop = 0.85; c.sway = 1.3
            c.headR = (22, 18.5)
        case .squirrel:
            c = CritterSpec(fur: "c97a45", shade: "a3582a", belly: "f6e2c8"); c.inner = "eab08c"
            c.ears = .pointy; c.earSize = 0.75; c.muzzle = .cat; c.tail = .bushy; c.extras = [.earFluff, .chest]
            c.hop = 1.35; c.torso = (18, 20); c.headY = 62; c.headR = (19.5, 17)
        case .hamster:
            c = CritterSpec(fur: "f0c27a", shade: "d79d4f", belly: "fff6e6"); c.inner = "f3b0a8"
            c.ears = .round; c.earSize = 0.7; c.muzzle = .cat; c.extras = [.pouches, .whiskers, .chest]
            c.torso = (24, 20); c.torsoY = 26; c.headY = 52; c.headR = (22, 18); c.armLen = 12; c.legHip = 11
            c.hold = (24, 1.0); c.hop = 1.1
        case .cow:
            c = CritterSpec(fur: "fbf8f2", shade: "d8d2c8", belly: "fbf8f2"); c.accent = "3b3536"; c.snout = "f3b6b8"
            c.ears = .side; c.horns = .nubs; c.muzzle = .wide; c.tail = .tuft; c.limbs = .hooves; c.feet = .hooves
            c.extras = [.spots]; c.hop = 0.7; c.torso = (22, 22); c.hoof = "4a3d38"
        case .sheep:
            c = CritterSpec(fur: "fdf8ee", shade: "ded2bd", belly: "fffdf8"); c.ink = "5a4a40"
            c.ears = .side; c.earSize = 0.85; c.muzzle = .none; c.tail = .puff; c.limbs = .hooves; c.feet = .hooves
            c.extras = [.wool]; c.hop = 0.9; c.torso = (23, 22); c.hoof = "5a4a40"
        case .donkey:
            c = CritterSpec(fur: "aaa3ab", shade: "847c86", belly: "ebe6ea"); c.accent = "4c4448"; c.snout = "dcd5da"
            c.ears = .long; c.earSize = 1.05; c.muzzle = .wide; c.tail = .tuft; c.limbs = .hooves; c.feet = .hooves
            c.extras = [.mane, .chest]; c.hop = 0.8; c.sway = 0.8
        case .yak:
            c = CritterSpec(fur: "6b4f3c", shade: "4a3426", belly: "c9b29c"); c.accent = "523a2b"; c.ink = "2f221b"; c.snout = "8a6c57"
            c.ears = .side; c.earSize = 0.8; c.horns = .curved; c.muzzle = .wide; c.tail = .tuft; c.limbs = .hooves; c.feet = .hooves
            c.extras = [.shaggy]; c.hop = 0.65; c.sway = 0.8; c.torso = (24, 23); c.headR = (22, 18); c.hoof = "2f221b"
        case .rabbit:
            c = CritterSpec(fur: "f4ece4", shade: "d7c8ba", belly: "ffffff"); c.inner = "f5b8c0"
            c.ears = .long; c.muzzle = .cat; c.tail = .puff; c.extras = [.whiskers]; c.hop = 1.6
            c.headR = (20, 17.5); c.headY = 62
        case .bear:
            c = CritterSpec(fur: "a0704d", shade: "7a5133", belly: "e2c09a"); c.inner = "d9a882"
            c.ears = .round; c.earSize = 0.85; c.muzzle = .snout; c.extras = [.chest]; c.hop = 0.8
            c.torso = (23, 23); c.headR = (23, 19.5)
        case .elephant:
            c = CritterSpec(fur: "a9b6c9", shade: "8291a8", belly: "c9d3e1"); c.inner = "e8b8c6"; c.accent = "6e7c91"
            c.ears = .elephant; c.muzzle = .trunk; c.tail = .tuft; c.limbs = .hooves; c.feet = .hooves
            c.extras = [.tusks]; c.hop = 0.6; c.sway = 0.9; c.torso = (23, 23); c.headR = (22, 19); c.hoof = "dfe5ee"
        case .koala:
            c = CritterSpec(fur: "a7a9ad", shade: "85878c", belly: "eeeeec"); c.inner = "f7f6f3"; c.nose = "3a3538"
            c.ears = .round; c.earSize = 1.25; c.muzzle = .koala; c.extras = [.chest]; c.sleepyEyes = true; c.hop = 0.7
            c.headR = (23, 19)
        case .deer:
            c = CritterSpec(fur: "c98f5c", shade: "a56c3d", belly: "f6e6d2"); c.horn = "8a6446"; c.snout = "f6e6d2"; c.nose = "2f2522"
            c.ears = .side; c.horns = .antlers; c.muzzle = .snout; c.tail = .puff; c.limbs = .hooves; c.feet = .hooves
            c.extras = [.dots, .chest]; c.hop = 1.15; c.sway = 1.2; c.hoof = "5b3f2c"; c.headR = (20, 17.5)
        case .raccoon:
            c = CritterSpec(fur: "9d9ba3", shade: "77757e", belly: "e9e7ea"); c.accent = "3a383e"
            c.ears = .pointy; c.earSize = 0.8; c.muzzle = .snout; c.tail = .ringed; c.extras = [.mask, .whiskers, .chest]
            c.hop = 1.1
        case .chicken:
            c = CritterSpec(fur: "fffaf2", shade: "e2d8c8", belly: "fffaf2"); c.accent = "e8503f"; c.ink = "5a4a40"
            c.ears = .none; c.muzzle = .beak; c.tail = .feathers; c.limbs = .wings; c.feet = .bird
            c.extras = [.comb]; c.birdy = true; c.hop = 1.1; c.torso = (21, 21); c.headY = 60; c.headR = (18, 16.5)
        case .duck:
            c = CritterSpec(fur: "f7d35c", shade: "e0b23a", belly: "fbe48f"); c.beak = "f29a3a"; c.ink = "5a4630"
            c.ears = .none; c.muzzle = .bill; c.tail = .feathers; c.limbs = .wings; c.feet = .webbed
            c.birdy = true; c.sway = 1.5; c.hop = 0.9; c.torso = (21, 20); c.headY = 58; c.headR = (18, 16.5)
        case .owl:
            c = CritterSpec(fur: "9b7653", shade: "77583b", belly: "efdcbf"); c.beak = "e9b04a"
            c.ears = .tufts; c.muzzle = .owl; c.limbs = .wings; c.feet = .bird; c.extras = [.disc]
            c.eye = (w: 7.2, h: 7.8, dx: 8.5, y: 0.5); c.torso = (22, 24); c.torsoY = 30; c.headY = 62; c.headR = (22, 18)
            c.hop = 0.8; c.sway = 0.7
        case .fish:
            c = CritterSpec(fur: "f7964a", shade: "d9702a", belly: "ffd3a8"); c.accent = "f9b27a"
            c.ears = .none; c.muzzle = .none; c.tail = .fin; c.limbs = .fins; c.feet = .none
            c.extras = [.scales]; c.floaty = true; c.torso = (0, 0); c.headY = 40; c.headR = (24, 23)
            c.eye = (w: 6.6, h: 7.6, dx: 8.5, y: 4); c.armLen = 11; c.hold = (18, 0.95)
        default:
            return nil
        }
        return c
    }
}
