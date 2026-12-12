#include "render.hpp"
#include "hud.hpp"
#include "atlas.hpp"
#include <cmath>
namespace ngame {
using nge1::Camera2D; using nge1::IRenderer2D;
static void solid(IRenderer2D& r, float x, float y, float w, float h, uint32_t c) { r.sprite(1, x, y, w, h, c); }
static void spr(IRenderer2D& r, const atlas::R& a, float x, float y, float w, float h, uint32_t tint = 0xFFFFFFFFu, bool flip = false) {
  r.spriteUV(1, x, y, w, h, flip ? a.u1 : a.u0, a.v0, flip ? a.u0 : a.u1, a.v1, tint);
}
static void bar(IRenderer2D& r, float x, float y, float w, float frac, uint32_t col) {
  solid(r, x, y, w, 4, 0x000000AAu); solid(r, x, y, w * (frac < 0 ? 0 : frac), 4, col);
}
static int frameFor(const Battle& b, nge1::Entity e, const Unit& u) {
  UnitStats s = b.statsOf(u);
  float since = s.cooldown - u.cd;                                   // time since the last attack began
  if (u.type == UnitType::Miner && u.state == 1) return 4 + (int)(b.time * 4) % 3;
  if (u.cd > 0 && since < 0.45f) return 4 + std::min(2, (int)(since / 0.45f * 3));
  if (u.moving) return (int)(b.time * 8 + e) % 4;
  return 0;
}
void renderBattle(const Battle& b, const Camera2D& cam, IRenderer2D& r) {
  float W = cam.viewW, H = cam.viewH, ground = H * 0.70f;
  r.begin(W, H);
  solid(r, 0, 0, W, H * 0.35f, 0x3A2F4AFFu); solid(r, 0, H * 0.35f, W, H * 0.20f, 0x7A4F4AFFu); solid(r, 0, H * 0.55f, W, H * 0.15f, 0xC98A5AFFu);
  const float speeds[2] = {0.15f, 0.35f}; const uint32_t tints[2] = {0x5A4466FFu, 0x2B2238FFu}; const float lift[2] = {0.f, 26.f};
  for (int l = 0; l < 2; ++l) {                                      // two parallax ridge layers
    float off = std::fmod(cam.x * cam.ppu * speeds[l], 640.f);
    for (float x = -off - 640.f; x < W; x += 640.f) spr(r, atlas::ridge, x - 1, ground - 190 + lift[l], 642, 200, tints[l]);   // 2px overlap hides tile seams
  }
  solid(r, 0, ground, W, H - ground, 0x4A3A2AFFu); solid(r, 0, ground, W, 6, 0x6E5A3AFFu);
  for (int t = 0; t < 2; ++t) {
    float sx = cam.toScreenX(b.statueX[t]), mx = cam.toScreenX(b.mineX[t]);
    spr(r, atlas::mine, mx - 48, ground - 90, 96, 96);
    spr(r, t ? atlas::statue1 : atlas::statue0, sx - 48, ground - 184, 96, 192);
    bar(r, sx - 28, ground - 198, 56, (float)b.statueHp[t] / b.statueMax[t], 0xE8D860FFu);
  }
  for (auto e : b.units.entities()) {
    const Unit& u = b.units.get(e); UnitStats s = b.statsOf(u); bool hero = u.hero >= 0;
    float sx = cam.toScreenX(b.bodies.get(e).x); if (sx < -80 || sx > W + 80) continue;
    float size = hero ? 136 : 104, gy = ground + (e % 3) * 7 + 4, top = gy - size * (120.f / 128.f);
    spr(r, atlas::shadow, sx - size * 0.45f, gy - 7, size * 0.9f, size * 0.22f);
    if (hero) spr(r, atlas::glow, sx - size * 0.5f, gy - 9, size, size * 0.26f, u.team ? 0x6AA0E8C0u : 0xE8D860C0u);   // ring marks heroes (gold = yours, blue = enemy)
    spr(r, hero ? atlas::hero(u.hero, frameFor(b, e, u)) : atlas::unit((int)u.type, u.team, frameFor(b, e, u)), sx - size / 2, top, size, size, 0xFFFFFFFFu, u.team == 1);
    bar(r, sx - 14, top + 6, 28, (float)b.hp.get(e).hp / s.hp, 0x6AD16AFFu);
  }
  for (int i = 0; i < kBuyButtons; ++i) {
    Rect k = buyButton(i, W, H); bool ok = b.gold[0] >= stats((UnitType)i).cost;
    solid(r, k.x, k.y, k.w, k.h, ok ? 0x1E1A16E0u : 0x1E1A1690u);
    spr(r, atlas::unit(i, 0, 0), k.x + k.w / 2 - 30, k.y + 2, 60, 60, ok ? 0xFFFFFFFFu : 0xFFFFFF70u);
    solid(r, k.x + 8, k.y + k.h - 12, (k.w - 16) * (stats((UnitType)i).cost / 450.f), 6, ok ? 0xE8D860FFu : 0x7A7050FFu);
  }
  float gw = b.gold[0] / 10.f; solid(r, 10, 10, 8 + gw, 14, 0x000000A0u); solid(r, 14, 13, gw, 8, 0xE8D860FFu);
  r.end();
}
}
