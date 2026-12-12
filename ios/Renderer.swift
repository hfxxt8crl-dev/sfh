import Metal
import MetalKit
import UIKit

struct Vertex { var x, y, u, v, r, g, b, a: Float }

struct HudRect {
    var x, y, w, h: Float
    func contains(_ px: Float, _ py: Float) -> Bool { px >= x && px < x + w && py >= y && py < y + h }
}

/// HUD layout shared by the renderer (drawing) and the view (hit-testing).
enum Hud {
    static let buttons = 5   // Miner, Swordsman, Archer, Knight, Musketeer
    static var insetX: Float = 0         // safe-area insets in virtual units (notch / home indicator), set by the view every frame
    static var insetBottom: Float = 0
    static func hero(viewW: Float, viewH: Float) -> HudRect {                 // hero ability button, above the buy bar on the right
        HudRect(x: viewW - 100 - insetX, y: viewH - 76 - 8 - 96 - insetBottom, w: 92, h: 92)
    }
    static func button(_ i: Int, viewW: Float, viewH: Float) -> HudRect {
        let h: Float = 76, gap: Float = 8, usable = viewW - 2 * insetX
        let w = (usable - gap * Float(buttons + 1)) / Float(buttons)
        return HudRect(x: insetX + gap + Float(i) * (w + gap), y: viewH - h - gap - insetBottom, w: w, h: h)
    }
}

private let shaderSource = """
#include <metal_stdlib>
using namespace metal;
struct V { float x; float y; float u; float v; float r; float g; float b; float a; };
struct O { float4 pos [[position]]; float2 uv; float4 col; };
vertex O vs(uint vid [[vertex_id]], constant V* v [[buffer(0)]], constant float2& vp [[buffer(1)]]) {
    O o; V a = v[vid];
    o.pos = float4(a.x / vp.x * 2.0 - 1.0, 1.0 - a.y / vp.y * 2.0, 0.0, 1.0);
    o.uv = float2(a.u, a.v);
    o.col = float4(a.r, a.g, a.b, a.a);
    return o;
}
fragment float4 fs(O in [[stage_in]], texture2d<float> tex [[texture(0)]], sampler smp [[sampler(0)]]) {
    return tex.sample(smp, in.uv) * in.col;
}
"""

final class Renderer {
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let sampler: MTLSamplerState
    private let atlas: MTLTexture
    private var verts: [Vertex] = []
    private var clock: Float = 0

    init?(view: MTKView) {
        guard let device = view.device ?? MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let url = Bundle.main.url(forResource: "atlas", withExtension: "png"),
              let atlas = try? MTKTextureLoader(device: device).newTexture(URL: url, options: [MTKTextureLoader.Option.SRGB: false, MTKTextureLoader.Option.origin: MTKTextureLoader.Origin.topLeft])
        else { return nil }
        self.device = device; self.queue = queue; self.atlas = atlas
        view.device = device
        view.colorPixelFormat = .bgra8Unorm

        guard let lib = try? device.makeLibrary(source: shaderSource, options: nil) else { return nil }
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = lib.makeFunction(name: "vs")
        d.fragmentFunction = lib.makeFunction(name: "fs")
        let ca = d.colorAttachments[0]!
        ca.pixelFormat = view.colorPixelFormat
        ca.isBlendingEnabled = true
        ca.sourceRGBBlendFactor = .sourceAlpha
        ca.destinationRGBBlendFactor = .oneMinusSourceAlpha
        ca.sourceAlphaBlendFactor = .one
        ca.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        guard let pso = try? device.makeRenderPipelineState(descriptor: d) else { return nil }
        pipeline = pso

        let sd = MTLSamplerDescriptor()
        sd.minFilter = .linear; sd.magFilter = .linear
        sd.sAddressMode = .clampToEdge; sd.tAddressMode = .clampToEdge
        guard let smp = device.makeSamplerState(descriptor: sd) else { return nil }
        sampler = smp
    }

    // MARK: - Drawing primitives

    private func color(_ c: UInt32) -> (Float, Float, Float, Float) {
        (Float((c >> 24) & 255) / 255, Float((c >> 16) & 255) / 255, Float((c >> 8) & 255) / 255, Float(c & 255) / 255)
    }

    func solid(_ x: Float, _ y: Float, _ w: Float, _ h: Float, _ c: UInt32) {
        sprite(Atlas.solid, x, y, w, h, tint: c)
    }

    func sprite(_ uv: UVRect, _ x: Float, _ y: Float, _ w: Float, _ h: Float, tint: UInt32 = 0xFFFFFFFF, flip: Bool = false) {
        let (r, g, b, a) = color(tint)
        let u0 = flip ? uv.u1 : uv.u0, u1 = flip ? uv.u0 : uv.u1
        let x1 = x + w, y1 = y + h
        verts.append(Vertex(x: x,  y: y,  u: u0, v: uv.v0, r: r, g: g, b: b, a: a))
        verts.append(Vertex(x: x1, y: y,  u: u1, v: uv.v0, r: r, g: g, b: b, a: a))
        verts.append(Vertex(x: x,  y: y1, u: u0, v: uv.v1, r: r, g: g, b: b, a: a))
        verts.append(Vertex(x: x1, y: y,  u: u1, v: uv.v0, r: r, g: g, b: b, a: a))
        verts.append(Vertex(x: x1, y: y1, u: u1, v: uv.v1, r: r, g: g, b: b, a: a))
        verts.append(Vertex(x: x,  y: y1, u: u0, v: uv.v1, r: r, g: g, b: b, a: a))
    }

    private func pack(_ r: Float, _ g: Float, _ b: Float, _ a: Float = 1) -> UInt32 {
        let cr = UInt32(max(0, min(255, r))), cg = UInt32(max(0, min(255, g))), cb = UInt32(max(0, min(255, b))), ca = UInt32(max(0, min(255, a * 255)))
        return (cr << 24) | (cg << 16) | (cb << 8) | ca
    }

    private func bar(_ x: Float, _ y: Float, _ w: Float, _ frac: Float, _ c: UInt32, h: Float = 5) {
        solid(x - 1, y - 1, w + 2, h + 2, 0x000000C0)
        solid(x, y, w, h, 0x00000080)
        solid(x, y, w * max(0, min(1, frac)), h, c)
    }

    /// Deterministic pseudo-random value in 0...1 for (index, salt): scenery stays put as the camera moves.
    private func hash01(_ i: Int, _ salt: Int = 0) -> Float {
        var x = UInt32(truncatingIfNeeded: i) &* 2654435761 &+ UInt32(truncatingIfNeeded: salt) &* 40503 &+ 12345
        x ^= x >> 15; x = x &* 2246822519; x ^= x >> 13; x = x &* 3266489917; x ^= x >> 16
        return Float(x & 0xFFFFFF) / Float(0xFFFFFF)
    }

    /// Calls body(tileIndex, screenX) for every tile of width `span` visible at the given scroll offset.
    private func forTiles(span: Float, offset: Float, width: Float, _ body: (Int, Float) -> Void) {
        var i = Int(floorf(offset / span))
        while true {
            let x = Float(i) * span - offset
            if x > width { break }
            if x + span >= 0 { body(i, x) }
            i += 1
        }
    }

    private func animationFrame(_ u: NGEUnit, time: Float) -> Int {
        if u.type == 0 && u.state == 1 { return 4 + Int(time * 4) % 3 }                       // miner digging
        if u.sinceAttack >= 0 && u.sinceAttack < 0.45 { return 4 + min(2, Int(u.sinceAttack / 0.45 * 3)) }
        if u.moving != 0 { return (Int(time * 8) + Int(u.id)) % 4 }                           // walk cycle
        return 0
    }

    // MARK: - Chapter palettes (sky, ridges, ground) with weather tint

    private struct Palette {
        var skyTop: (Float, Float, Float), skyBottom: (Float, Float, Float)
        var far: UInt32, mid: UInt32, prop: UInt32
        var ground: UInt32, groundDark: UInt32, line: UInt32
        var sun: UInt32, cloud: UInt32
        var night: Bool
    }

    private static let palettes: [Palette] = [
        Palette(skyTop: (36, 26, 52), skyBottom: (214, 110, 70), far: 0x6A4A62FF, mid: 0x3E2C4AFF, prop: 0x1A1220FF, ground: 0x3A2C24FF, groundDark: 0x2A201AFF, line: 0x7A5A3AFF, sun: 0xFFB070FF, cloud: 0xC08070A0, night: false),
        Palette(skyTop: (70, 92, 130), skyBottom: (220, 200, 190), far: 0x8A9AB8FF, mid: 0x5A6C8CFF, prop: 0x1F2A3AFF, ground: 0x6A6E72FF, groundDark: 0x4E5258FF, line: 0xC8CCD4FF, sun: 0xFFF0D0FF, cloud: 0xF0F4FFB0, night: false),
        Palette(skyTop: (70, 76, 80), skyBottom: (160, 160, 140), far: 0x7A8078FF, mid: 0x565C58FF, prop: 0x22282AFF, ground: 0x4A4A3AFF, groundDark: 0x35352AFF, line: 0x8A8A6AFF, sun: 0xE8E0B8C0, cloud: 0xB8BCB8A0, night: false),
        Palette(skyTop: (28, 24, 44), skyBottom: (96, 74, 96), far: 0x5A4A6AFF, mid: 0x3A2E4AFF, prop: 0x140F1CFF, ground: 0x32283AFF, groundDark: 0x251C2CFF, line: 0x6A5A7AFF, sun: 0x9A8AB0FF, cloud: 0x786888A0, night: true),
        Palette(skyTop: (96, 150, 200), skyBottom: (240, 200, 130), far: 0xC89A6AFF, mid: 0xA87A4EFF, prop: 0x4A341FFF, ground: 0xA88458FF, groundDark: 0x8A6A44FF, line: 0xD8B880FF, sun: 0xFFE8A8FF, cloud: 0xFFF4DCB0, night: false),
        Palette(skyTop: (40, 90, 92), skyBottom: (180, 214, 190), far: 0x7AA89AFF, mid: 0x4E7E72FF, prop: 0x1A3A36FF, ground: 0x3A5648FF, groundDark: 0x2A4036FF, line: 0x86B8A0FF, sun: 0xF4FFE0FF, cloud: 0xE0F4ECB0, night: false),
        Palette(skyTop: (22, 12, 24), skyBottom: (190, 60, 40), far: 0x7A2E3AFF, mid: 0x48202EFF, prop: 0x180A10FF, ground: 0x30201CFF, groundDark: 0x22150FFF, line: 0x8A4A30FF, sun: 0xFF7040FF, cloud: 0x8A4040A0, night: true),
    ]

    private func weatherTint(_ c: (Float, Float, Float), _ weather: Int32) -> (Float, Float, Float) {
        switch weather {
        case 1, 4: return (c.0 * 0.62 + 20, c.1 * 0.62 + 22, c.2 * 0.66 + 26)          // rain / storm: darker, grey
        case 2: return (c.0 * 0.5 + 100, c.1 * 0.5 + 104, c.2 * 0.5 + 108)             // fog: washed out
        case 3: return (c.0 * 0.6 + 80, c.1 * 0.6 + 86, c.2 * 0.6 + 96)                // snow: pale
        default: return c
        }
    }

    // MARK: - World background (shared by the battle and the title screen)

    private func drawBackground(_ cam: Camera, ground: Float, pal: Palette, weather: Int32, time: Float) {
        let W = cam.viewW
        let top = weatherTint(pal.skyTop, weather), bot = weatherTint(pal.skyBottom, weather)
        let bands = 30, horizon = ground + 6
        for i in 0..<bands {                                                                   // smooth sky gradient
            let t0 = Float(i) / Float(bands), t = t0 * t0 * (3 - 2 * t0)
            solid(0, horizon * t0, W, horizon / Float(bands) + 1, pack(top.0 + (bot.0 - top.0) * t, top.1 + (bot.1 - top.1) * t, top.2 + (bot.2 - top.2) * t))
        }
        if pal.night || weather == 4 {                                                         // stars
            for i in 0..<46 {
                let tw = 0.5 + 0.5 * sinf(time * (0.8 + hash01(i, 3)) + Float(i))
                let a = UInt32(tw * 200)
                solid(hash01(i, 1) * W, hash01(i, 2) * horizon * 0.5, 2, 2, 0xFFFFFF00 | a)
            }
        }
        let sunX = W * 0.72 - cam.x * cam.ppu * 0.01
        if pal.night { sprite(Atlas.moon, sunX - 55, horizon * 0.16, 110, 110, tint: pal.sun) }
        else { sprite(Atlas.sun, sunX - 110, horizon * 0.22 - 60, 220, 220, tint: pal.sun) }
        forTiles(span: 360, offset: cam.x * cam.ppu * 0.04 + time * 4, width: W) { i, x in      // slow clouds
            if hash01(i, 5) < 0.7 {
                let w = 220 + hash01(i, 6) * 160
                sprite(hash01(i, 7) < 0.5 ? Atlas.cloud1 : Atlas.cloud2, x + hash01(i, 8) * 120, horizon * (0.1 + hash01(i, 9) * 0.28), w, w * 0.375, tint: pal.cloud)
            }
        }
        forTiles(span: 1100, offset: cam.x * cam.ppu * 0.08, width: W) { i, x in               // distant fortress silhouettes
            if hash01(i, 11) < 0.6 { sprite(Atlas.castle, x + hash01(i, 12) * 500, ground - 150, 380, 190, tint: (pal.far & 0xFFFFFF00) | 0xD0) }
        }
        forTiles(span: 640, offset: cam.x * cam.ppu * 0.12, width: W) { _, x in sprite(Atlas.ridge, x - 1, ground - 232, 642, 250, tint: pal.far) }
        forTiles(span: 640, offset: cam.x * cam.ppu * 0.26 + 200, width: W) { _, x in sprite(Atlas.ridge, x - 1, ground - 168, 642, 220, tint: pal.mid) }
        forTiles(span: 150, offset: cam.x * cam.ppu * 0.55, width: W) { i, x in                  // mid-ground trees / ruins / tents
            let hv = hash01(i, 21)
            if hv > 0.62 { return }
            let k = 0.8 + hash01(i, 22) * 0.6, px = x + hash01(i, 23) * 120
            switch (hv < 0.2 ? 0 : hv < 0.4 ? 1 : hv < 0.52 ? 2 : 3) {
            case 0: sprite(Atlas.pine, px, ground - 118 * k + 6, 66 * k, 110 * k, tint: pal.prop)
            case 1: sprite(Atlas.tree, px, ground - 112 * k + 6, 88 * k, 108 * k, tint: pal.prop)
            case 2: sprite(Atlas.ruin, px, ground - 96 * k + 6, 72 * k, 96 * k, tint: pal.prop)
            default: sprite(Atlas.tent, px, ground - 60 * k + 6, 90 * k, 62 * k, tint: pal.prop)
            }
        }
        // ground: banded gradient + lane line
        let gh = cam.viewH - ground
        for i in 0..<6 {
            let t = Float(i) / 5
            let c = mixColor(pal.ground, pal.groundDark, t)
            solid(0, ground + gh * Float(i) / 6, W, gh / 6 + 1, c)
        }
        solid(0, ground, W, 5, pal.line)
        solid(0, ground + 5, W, 3, 0x00000040)
        // foreground details tied to world coordinates
        let first = Int(floorf(cam.x / 2.5)) - 1, last = Int(floorf((cam.x + cam.visibleWidth) / 2.5)) + 1
        if first <= last {
            for k in first...last {
                let hv = hash01(k, 31)
                if hv > 0.7 { continue }
                let wx = Float(k) * 2.5 + hash01(k, 32) * 2, sx = cam.toScreenX(wx), y = ground + 14 + hash01(k, 33) * (gh * 0.42)
                if hv < 0.35 { sprite(Atlas.tuft, sx, y, 34, 22, tint: (pal.line & 0xFFFFFF00) | 0xA0) }
                else { sprite(Atlas.rock, sx, y, 26 + hash01(k, 34) * 16, 18 + hash01(k, 35) * 10, tint: (pal.groundDark & 0xFFFFFF00) | 0xE0) }
            }
        }
        for m in 1..<4 {                                                                        // lane markers: yours (ember), midfield, theirs (steel)
            let wx = Float(m) * 50, sx = cam.toScreenX(wx)
            if sx < -30 || sx > W + 30 { continue }
            let tint: UInt32 = m == 1 ? 0xC9402FFF : (m == 2 ? 0xE8D070FF : 0x3E68A0FF)
            sprite(Atlas.pole, sx - 14, ground - 104, 28, 112, tint: tint)
        }
    }

    private func mixColor(_ a: UInt32, _ b: UInt32, _ t: Float) -> UInt32 {
        func ch(_ sh: UInt32) -> Float { Float((a >> sh) & 255) * (1 - t) + Float((b >> sh) & 255) * t }
        return pack(ch(24), ch(16), ch(8), 1)
    }

    // MARK: - Battle

    private func drawBattle(_ s: NGEState, _ units: [NGEUnit], _ cam0: Camera, vfx: VFX, chapter: Int) {
        var cam = cam0
        let shakeX = vfx.shake * sinf(clock * 70) * 0.8, shakeY = vfx.shake * cosf(clock * 83) * 0.6
        cam.x += shakeX / cam.scale
        let W = cam.viewW, H = cam.viewH, ground = H * 0.68 + shakeY
        let pal = Renderer.palettes[max(0, min(Renderer.palettes.count - 1, chapter))]
        drawBackground(cam, ground: ground, pal: pal, weather: s.weather, time: clock)
        if s.hillX1 > s.hillX0 {                                                           // central hill: a smooth mound
            let x0 = cam.toScreenX(s.hillX0), x1 = cam.toScreenX(s.hillX1), mid = (x0 + x1) / 2, half = (x1 - x0) / 2
            for i in 0..<16 {
                let u = Float(i) / 16, w = half * sqrtf(max(0, 1 - u * u)), hgt = 26 * u
                solid(mid - w, ground - hgt - 4, w * 2, 4 + 26 / 16, mixColor(pal.line, pal.ground, u))
            }
            solid(x0, ground - 4, x1 - x0, 6, pal.ground)
        }
        let statueX = [s.statueX0, s.statueX1], mineX = [s.mineX0, s.mineX1], hp = [s.statueHp0, s.statueHp1]
        for t in 0..<2 {
            let sx = cam.toScreenX(statueX[t]), mx = cam.toScreenX(mineX[t])
            sprite(Atlas.shadow, mx - 60, ground - 10, 120, 28)
            sprite(Atlas.mine, mx - 60, ground - 112, 120, 120)
            sprite(Atlas.shadow, sx - 64, ground - 10, 128, 30)
            sprite(t == 0 ? Atlas.statue0 : Atlas.statue1, sx - 62, ground - 236, 124, 248)
            bar(sx - 40, ground - 254, 80, hp[t], t == 0 ? 0xE8D060FF : 0x7AA8E8FF, h: 7)
        }
        for u in units {
            let sx = cam.toScreenX(u.x)
            if sx < -100 || sx > W + 100 { continue }
            let isHero = u.hero >= 0
            let size: Float = isHero ? 150 : 114, gy = ground + 6 + Float(u.id % 3) * 8, top = gy - size * (120.0 / 128.0)
            sprite(Atlas.shadow, sx - size * 0.42, gy - 8, size * 0.84, size * 0.2)
            if isHero { sprite(Atlas.glow, sx - size * 0.5, gy - 11, size, size * 0.26, tint: u.team == 0 ? 0xE8D860C0 : 0x6AA0E8C0) }
            let uv = isHero ? Atlas.hero(id: Int(u.hero), frame: animationFrame(u, time: s.time))
                            : Atlas.unit(type: Int(u.type), team: Int(u.team), frame: animationFrame(u, time: s.time))
            sprite(uv, sx - size / 2, top, size, size, flip: u.team == 1)
            if u.hpFrac < 0.999 || isHero { bar(sx - 16, top + 8, 32, u.hpFrac, isHero ? (u.team == 0 ? 0xE8D860FF : 0xE86A6AFF) : (u.team == 0 ? 0x6AD16AFF : 0xE0644AFF), h: 4) }
            if u.buff != 0 {
                let cols: [UInt32] = [0, 0xE8D860FF, 0x78B4E8FF, 0xE87850FF, 0xB478E8FF]
                solid(sx - 5, top - 2, 10, 10, cols[Int(u.buff)])
            }
        }
        vfx.draw(into: self, cam: cam, ground: ground)
    }

    private func drawHud(_ s: NGEState, _ cam: Camera, costs: [Int32]) {
        let W = cam.viewW, H = cam.viewH
        for i in 0..<Hud.buttons {
            let k = Hud.button(i, viewW: W, viewH: H), ok = s.gold >= costs[i]
            solid(k.x - 1, k.y - 1, k.w + 2, k.h + 2, ok ? 0xB89A48C0 : 0x40384080)
            solid(k.x, k.y, k.w, k.h, ok ? 0x1E1A16F0 : 0x1E1A16A0)
            sprite(Atlas.unit(type: i, team: 0, frame: 0), k.x + k.w / 2 - 34, k.y - 2, 68, 68, tint: ok ? 0xFFFFFFFF : 0xFFFFFF70)
            solid(k.x + 8, k.y + k.h - 9, (k.w - 16) * Float(costs[i]) / 450, 4, ok ? 0xE8D860FF : 0x7A7050FF)
        }
        solid(10 + Hud.insetX, 12, 150, 26, 0x000000A0)
        solid(14 + Hud.insetX, 17, 16, 16, 0xE8C040FF)                                                  // coin; the amount is a UIKit label
        if s.heroAlive != 0 {
            let k = Hud.hero(viewW: W, viewH: H), ready = s.heroCd <= 0
            solid(k.x - 2, k.y - 2, k.w + 4, k.h + 4, ready ? 0xE8C850E0 : 0x504838C0)
            solid(k.x, k.y, k.w, k.h, ready ? 0x3A2A10F0 : 0x1E1A16E0)
            sprite(Atlas.hero(id: Int(s.heroId), frame: 0), k.x + 4, k.y + 2, k.w - 8, k.h - 8, tint: ready ? 0xFFFFFFFF : 0xFFFFFF80)
            let frac = ready ? 1 : 1 - min(1, s.heroCd / max(s.heroCdMax, 1))
            solid(k.x + 6, k.y + k.h - 10, (k.w - 12) * frac, 6, ready ? 0xE8D860FF : 0x7A7050FF)
        }
    }

    /// Weather overlay (drawn above the battle, below the HUD). weather: 1 rain, 2 fog, 3 snow, 4 sandstorm.
    private func drawWeather(_ s: NGEState, _ cam: Camera) {
        let W = cam.viewW, H = cam.viewH, t = clock
        switch s.weather {
        case 1:                                                                             // rain streaks
            for i in 0..<110 {
                let fx = fmodf(Float(i) * 97.3, W), fy = fmodf(Float(i) * 53.7 + t * 620, H)
                solid(fx, fy, 2, 16, 0xA8C8F0A0)
            }
            solid(0, 0, W, H, 0x20304818)
        case 2:                                                                             // fog banks
            solid(0, 0, W, H, 0xC8CCD040)
            for i in 0..<5 { solid(fmodf(Float(i) * 260 + t * 12, W + 300) - 300, H * (0.38 + Float(i) * 0.07), 420, 60, 0xE0E4E830) }
        case 3:                                                                             // snow
            for i in 0..<130 {
                let fx = fmodf(Float(i) * 83.1 + sinf(t + Float(i)) * 14, W), fy = fmodf(Float(i) * 47.9 + t * 60, H)
                solid(fx, fy, 3, 3, 0xFFFFFFD0)
            }
            solid(0, 0, W, H, 0xD8E4F020)
        case 4:                                                                             // sandstorm
            solid(0, 0, W, H, 0xC8964830)
            for i in 0..<70 { solid(fmodf(Float(i) * 71.3 + t * 420, W), fmodf(Float(i) * 39.1, H), 28, 2, 0xE8C88890) }
        default: break
        }
    }

    /// Pulsing gold frame that points at the HUD element the tutorial is asking for.
    private func drawHighlight(_ r: HudRect, time: Float) {
        let a = UInt32((0.55 + 0.45 * sinf(time * 6)) * 255), c: UInt32 = 0xFFD84000 | a, t: Float = 4
        solid(r.x - t, r.y - t, r.w + 2 * t, t, c); solid(r.x - t, r.y + r.h, r.w + 2 * t, t, c)
        solid(r.x - t, r.y, t, r.h, c); solid(r.x + r.w, r.y, t, r.h, c)
    }

    /// Opening cinematic: eight paintings cross-faded with a slow push-in (alpha/scale come from the C++ timeline).
    private func drawIntro(_ s: NGEState, _ cam: Camera, game: OpaquePointer) {
        let W = cam.viewW, H = cam.viewH
        solid(0, 0, W, H, 0x0A0806FF)
        let cover = max(W / 512, H / 288)
        for i in 0..<8 {
            let a = nge_intro_alpha(game, Int32(i)); if a <= 0.001 { continue }
            let sc = nge_intro_scale(game, Int32(i)), dw = 512 * cover * sc, dh = 288 * cover * sc
            sprite(Atlas.intros[i], (W - dw) / 2, (H - dh) / 2, dw, dh, tint: 0xFFFFFF00 | UInt32(a * 255))
        }
        solid(0, H * 0.70, W, H * 0.30, 0x00000070)                                           // darker band so subtitles stay readable
        solid(0, 0, W, H * 0.07, 0x00000080); solid(0, H * 0.93, W, H * 0.07, 0x00000080)    // cinematic letterbox
    }

    /// Title / level-select backdrop: the chapter-1 dusk, slowly drifting, with a big banner on a ridge.
    private func drawMenuBackdrop(_ cam0: Camera, chapter: Int) {
        var cam = cam0; cam.x = 40 + clock * 0.35
        let ground = cam.viewH * 0.74, pal = Renderer.palettes[max(0, min(6, chapter))]
        drawBackground(cam, ground: ground, pal: pal, weather: 0, time: clock)
        let bx = cam.viewW * 0.5
        sprite(Atlas.pole, bx - 30, ground - 250, 60, 256, tint: 0xC9402FFF)
        solid(0, ground + 8, cam.viewW, cam.viewH - ground, 0x00000050)
    }

    // MARK: - Frame

    func draw(in view: MTKView, state s: NGEState, units: [NGEUnit], camera cam: Camera, costs: [Int32], game: OpaquePointer, highlight: HudRect? = nil, vfx: VFX, chapter: Int, dt: Float) {
        clock += dt
        verts.removeAll(keepingCapacity: true)
        if s.phase == Int32(NGE_PHASE_INTRO) { drawIntro(s, cam, game: game) }
        else if s.phase == Int32(NGE_PHASE_MENU) { drawMenuBackdrop(cam, chapter: chapter); vfx.draw(into: self, cam: cam, ground: cam.viewH * 0.74) }
        else { drawBattle(s, units, cam, vfx: vfx, chapter: chapter); drawWeather(s, cam); drawHud(s, cam, costs: costs); if let h = highlight { drawHighlight(h, time: clock) } }

        guard let drawable = view.currentDrawable, let pass = view.currentRenderPassDescriptor,
              let cb = queue.makeCommandBuffer(), let enc = cb.makeRenderCommandEncoder(descriptor: pass) else { return }
        if !verts.isEmpty, let buf = device.makeBuffer(bytes: verts, length: verts.count * MemoryLayout<Vertex>.stride, options: .storageModeShared) {
            var vp: [Float] = [cam.viewW, cam.viewH]
            enc.setRenderPipelineState(pipeline)
            enc.setVertexBuffer(buf, offset: 0, index: 0)
            enc.setVertexBytes(&vp, length: MemoryLayout<Float>.stride * 2, index: 1)
            enc.setFragmentTexture(atlas, index: 0)
            enc.setFragmentSamplerState(sampler, index: 0)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: verts.count)
        }
        enc.endEncoding()
        cb.present(drawable)
        cb.commit()
    }
}
