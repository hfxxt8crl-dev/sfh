import Foundation

/// Lightweight particle effects driven by simulation events: projectiles, hit sparks, death ghosts, dust, ability rings, stone chips, embers.
/// Horizontal positions are in world units, heights are virtual pixels above the ground line.
final class VFX {
    enum Kind { case spark, chip, dust, arrow, bullet, ghost, ring, flash, ember, coin }
    struct P {
        var kind: Kind
        var x: Float, h: Float
        var vx: Float = 0, vh: Float = 0
        var life: Float, maxLife: Float
        var size: Float = 3
        var color: UInt32 = 0xFFFFFFFF
        var x2: Float = 0          // arrows/bullets: target position
        var arc: Float = 0         // arrows: peak height
        var a: Int = 0, b: Int = 0, c: Int = 0   // ghosts: unit type, team, hero
    }
    var items: [P] = []
    var shake: Float = 0

    private func r(_ lo: Float, _ hi: Float) -> Float { Float.random(in: lo...hi) }
    private func add(_ p: P) { if items.count < 700 { items.append(p) } }
    private static let heroColors: [UInt32] = [0xE8C850FF, 0x6E9654FF, 0xECECF2FF, 0xE88634FF, 0x40AC8CFF, 0x3CACC4FF, 0x8E48ACFF, 0x962230FF]

    // MARK: Events

    func handle(_ e: NGEEvent) {
        switch e.kind {
        case Int32(NGE_EV_ATTACK):
            let ranged = (e.flag & 1) != 0
            let isGun = e.type == 4 || (e.type == 5 && (e.hero == 1 || e.hero == 3 || e.hero == 6))
            let dir: Float = e.tx >= e.x ? 1 : -1
            if ranged {
                let dist = abs(e.tx - e.x)
                if isGun {
                    add(P(kind: .bullet, x: e.x + dir * 1.2, h: 42, life: 0, maxLife: max(0.08, dist / 160), size: 4, color: 0xFFE9A0FF, x2: e.tx, a: Int(e.type)))
                    add(P(kind: .flash, x: e.x + dir * 1.6, h: 42, life: 0, maxLife: 0.12, size: 26, color: 0xFFD070FF))
                    for _ in 0..<4 { add(P(kind: .dust, x: e.x + dir * 2, h: 44, vx: dir * r(1, 4), vh: r(8, 30), life: 0, maxLife: r(0.5, 0.9), size: r(8, 14), color: 0xC8C8C8A0)) }
                    shake = min(shake + (e.hero == 3 ? 3.0 : 0.6), 14)
                } else {
                    add(P(kind: .arrow, x: e.x + dir, h: 46, life: 0, maxLife: max(0.2, dist / 55), size: 3, color: 0xE8E0C8FF, x2: e.tx, arc: min(60, 14 + dist * 1.4)))
                }
            } else {
                spark(at: e.tx, h: 40, count: 6, color: 0xFFE8B0FF)
                add(P(kind: .flash, x: e.tx, h: 40, life: 0, maxLife: 0.1, size: 22, color: 0xFFFFFFC0))
            }
        case Int32(NGE_EV_DEATH):
            add(P(kind: .ghost, x: e.x, h: 0, vh: -6, life: 0, maxLife: 0.8, a: Int(e.type), b: Int(e.team), c: Int(e.hero)))
            for _ in 0..<5 { add(P(kind: .dust, x: e.x + r(-1, 1), h: r(0, 12), vx: r(-2, 2), vh: r(10, 30), life: 0, maxLife: r(0.6, 1.0), size: r(10, 16), color: 0x9A8670A0)) }
            shake = min(shake + (e.hero >= 0 ? 4 : 0.5), 14)
        case Int32(NGE_EV_STATUE_HIT):
            for _ in 0..<7 { add(P(kind: .chip, x: e.tx + r(-1.5, 1.5), h: r(50, 110), vx: r(-6, 6), vh: r(30, 130), life: 0, maxLife: r(0.5, 0.9), size: r(3, 6), color: 0x9A9488FF)) }
            for _ in 0..<2 { add(P(kind: .dust, x: e.tx + r(-1, 1), h: r(40, 100), vx: r(-1, 1), vh: r(8, 20), life: 0, maxLife: 0.8, size: 14, color: 0xB0A898A0)) }
            shake = min(shake + 2.5, 14)
        case Int32(NGE_EV_ABILITY):
            let col = (e.hero >= 0 && Int(e.hero) < VFX.heroColors.count) ? VFX.heroColors[Int(e.hero)] : 0xFFFFFFFF
            add(P(kind: .ring, x: e.x, h: 4, life: 0, maxLife: 0.7, size: 40, color: col))
            add(P(kind: .ring, x: e.x, h: 4, life: -0.12, maxLife: 0.7, size: 30, color: col))
            for _ in 0..<16 { add(P(kind: .spark, x: e.x + r(-2, 2), h: r(0, 20), vx: r(-3, 3), vh: r(40, 140), life: 0, maxLife: r(0.6, 1.1), size: 3, color: col)) }
            shake = min(shake + (e.hero == 3 ? 6 : 3), 14)
        case Int32(NGE_EV_BUY):
            add(P(kind: .ring, x: e.x, h: 2, life: 0, maxLife: 0.4, size: 16, color: 0xE8C850FF))
            for _ in 0..<5 { add(P(kind: .coin, x: e.x + r(-1, 1), h: r(10, 30), vx: r(-1.5, 1.5), vh: r(60, 120), life: 0, maxLife: 0.7, size: 4, color: 0xFFD84AFF)) }
        case Int32(NGE_EV_VICTORY):
            for _ in 0..<40 { add(P(kind: .chip, x: e.tx + r(-4, 4), h: r(20, 170), vx: r(-12, 12), vh: r(40, 200), life: 0, maxLife: r(0.8, 1.6), size: r(3, 8), color: 0x948C80FF)) }
            for _ in 0..<12 { add(P(kind: .dust, x: e.tx + r(-4, 4), h: r(10, 100), vx: r(-3, 3), vh: r(10, 40), life: 0, maxLife: 1.6, size: r(16, 28), color: 0xB0A898A0)) }
            shake = 14
        default: break
        }
    }

    private func spark(at x: Float, h: Float, count: Int, color: UInt32) {
        for _ in 0..<count { add(P(kind: .spark, x: x + r(-0.4, 0.4), h: h + r(-6, 6), vx: r(-8, 8), vh: r(20, 90), life: 0, maxLife: r(0.15, 0.4), size: r(2, 3.5), color: color)) }
    }

    /// Slow rising embers for the title / menu screens.
    func ambientEmbers(cameraX: Float, visible: Float) {
        if items.count < 90 && Float.random(in: 0...1) < 0.5 {
            add(P(kind: .ember, x: cameraX + r(0, visible), h: r(-10, 20), vx: r(-0.6, 0.6), vh: r(18, 50), life: 0, maxLife: r(3, 6), size: r(1.5, 3.5), color: 0xFF9A3CFF))
        }
    }

    // MARK: Simulation

    func update(_ dt: Float) {
        shake *= expf(-6 * dt)
        if shake < 0.05 { shake = 0 }
        var i = 0
        while i < items.count {
            items[i].life += dt
            if items[i].life < 0 { i += 1; continue }                         // delayed start
            let p = items[i]
            switch p.kind {
            case .spark, .chip, .coin:
                items[i].x += p.vx * dt; items[i].h += p.vh * dt; items[i].vh -= 260 * dt
                if items[i].h < 0 { items[i].h = 0; items[i].vh = -items[i].vh * 0.3; items[i].vx *= 0.6 }
            case .dust, .ember:
                items[i].x += p.vx * dt; items[i].h += p.vh * dt; items[i].vh *= 0.97
            case .ghost:
                items[i].h += p.vh * dt
            case .arrow, .bullet:
                if p.life >= p.maxLife {                                       // arrival: impact sparks
                    spark(at: p.x2, h: p.kind == .bullet ? 36 : 30, count: 5, color: 0xFFE8B0FF)
                    add(P(kind: .flash, x: p.x2, h: 34, life: 0, maxLife: 0.08, size: 18, color: 0xFFFFFFB0))
                }
            case .ring, .flash: break
            }
            if items[i].life >= items[i].maxLife { items.swapAt(i, items.count - 1); items.removeLast() } else { i += 1 }
        }
    }

    // MARK: Drawing

    func draw(into r: Renderer, cam: Camera, ground: Float) {
        for p in items where p.life >= 0 {
            let u = min(1, p.life / p.maxLife)
            let a = UInt32(max(0, min(1, 1 - u)) * 255)
            let sx = cam.toScreenX(p.x)
            if sx < -60 || sx > cam.viewW + 60 { if p.kind != .arrow && p.kind != .bullet { continue } }
            switch p.kind {
            case .spark, .coin:
                r.solid(sx - p.size / 2, ground - p.h - p.size / 2, p.size, p.size, (p.color & 0xFFFFFF00) | a)
            case .chip:
                r.solid(sx - p.size / 2, ground - p.h - p.size / 2, p.size, p.size, (p.color & 0xFFFFFF00) | a)
            case .ember:
                let flick = UInt32((0.55 + 0.45 * sinf(p.life * 9 + p.x)) * Float(a))
                r.solid(sx - p.size / 2, ground - p.h - p.size / 2, p.size, p.size, (p.color & 0xFFFFFF00) | flick)
            case .dust:
                let s = p.size * (1 + u * 1.6), al = UInt32(Float(p.color & 0xFF) * (1 - u))
                r.sprite(Atlas.glow, sx - s, ground - p.h - s * 0.4, s * 2, s * 0.8, tint: (p.color & 0xFFFFFF00) | al)
            case .flash:
                let s = p.size * (1 + u * 0.8)
                r.sprite(Atlas.glow, sx - s, ground - p.h - s * 0.5, s * 2, s, tint: (p.color & 0xFFFFFF00) | UInt32(Float(p.color & 0xFF) * (1 - u)))
            case .ring:
                let s = p.size * (1 + 5 * u), al = UInt32(Float(0xC0) * (1 - u))
                r.sprite(Atlas.glow, sx - s * 1.2, ground - p.h - s * 0.17, s * 2.4, s * 0.5, tint: (p.color & 0xFFFFFF00) | al)
            case .ghost:
                let size: Float = p.a == 5 ? 150 : 114, top = ground + 6 - size * (120.0 / 128.0) - p.h
                let uv = p.a == 5 ? Atlas.hero(id: p.c, frame: 0) : Atlas.unit(type: p.a, team: p.b, frame: 0)
                r.sprite(uv, sx - size / 2, top, size, size, tint: 0xFFFFFF00 | UInt32(max(0, 0.85 - u) * 255 * 0.9), flip: p.b == 1)
            case .arrow, .bullet:
                let dist = p.x2 - p.x, dir: Float = dist >= 0 ? 1 : -1
                let steps = p.kind == .arrow ? 5 : 3
                for k in 0..<steps {
                    let uu = max(0, u - Float(k) * (p.kind == .arrow ? 0.018 : 0.03))
                    let wx = p.x + dist * uu, hh = (p.kind == .arrow ? 46 + p.arc * sinf(Float.pi * uu) : 42 - 6 * uu)
                    let px = cam.toScreenX(wx), sz: Float = p.kind == .arrow ? 2.6 : 3.6 - Float(k) * 0.7
                    let alpha: UInt32 = k == 0 ? 255 : UInt32(max(60, 190 - 45 * k))
                    r.solid(px - sz / 2, ground - hh - sz / 2, sz + (k == 0 && p.kind == .arrow ? 2 * dir : 0), sz, (p.color & 0xFFFFFF00) | alpha)
                }
            }
        }
    }
}
