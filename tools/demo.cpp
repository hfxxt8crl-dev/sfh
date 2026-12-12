// Desktop/headless preview: AI vs AI match, writes PPM frames to the given directory.
#include "ai.hpp"
#include "render.hpp"
#include <nge1/softrender.hpp>
#include <cstdio>
#include <vector>
#include <string>
using namespace ngame;
int main(int argc, char** argv) {
  std::string dir = argc > 1 ? argv[1] : ".";
  Battle b; b.initMap(); b.spawnHero(0, 0); b.spawnHero(1, 3); b.hillX0 = 88; b.hillX1 = 112; SimpleAI p0; p0.team = 0; p0.setDifficulty(ngame::Difficulty::Hard); SimpleAI p1; p1.team = 1; p1.setDifficulty(ngame::Difficulty::Hard);
  nge1::Camera2D cam; cam.viewW = 960; cam.viewH = 540; cam.clamp();
  nge1::SoftSurface surf(960, 540);
  { std::string ap = dir + "/../NGE1/assets/atlas.rgba"; if (argc > 2) ap = argv[2]; FILE* f = std::fopen(ap.c_str(), "rb");
    if (f) { std::vector<unsigned char> buf(1024 * 3968 * 4); if (std::fread(buf.data(), 1, buf.size(), f) == buf.size()) surf.setTexture(buf.data(), 1024, 3968); std::fclose(f); } }
  nge1::BatchRenderer br([&](uint32_t, const nge1::Quad* q, size_t n) { for (size_t i = 0; i < n; ++i) surf.fill(q[i]); });
  int snap = 0; float next[] = {0.f, 40.f, 80.f, 120.f, 1e9f}; const float dt = 1.f / 30.f;
  for (int i = 0; i < 30 * 600 && b.winner < 0; ++i) {
    p0.tick(b, dt); p1.tick(b, dt); b.tick(dt);
    if (b.time >= next[snap]) {
      float mid = 0, n = 0; for (auto e : b.units.entities()) { mid += b.bodies.get(e).x; n += 1; }
      cam.zoom = 1.0f; cam.centerOn(n ? mid / n : 100.f);
      surf.clear(0x000000FF); renderBattle(b, cam, br);
      char path[256]; std::snprintf(path, sizeof path, "%s/frame_%d.ppm", dir.c_str(), snap); surf.writePPM(path);
      std::printf("t=%.0fs units=%d/%d gold=%d/%d statues=%d/%d draws=%d\n", b.time, b.alive(0), b.alive(1), b.gold[0], b.gold[1], b.statueHp[0], b.statueHp[1], br.drawCalls());
      ++snap;
    }
  }
  std::printf("winner=%d time=%.0fs\n", b.winner, b.time);
}
