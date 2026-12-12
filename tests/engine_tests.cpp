#include <nge1/cutscene.hpp>
#include <nge1/i18n.hpp>
#include "intro.hpp"
#include "battle.hpp"
#include "render.hpp"
#include "hud.hpp"
#include <nge1/camera.hpp>
#include <nge1/gesture.hpp>
#include <nge1/softrender.hpp>
#include <cmath>
#include <cstdio>
using namespace nge1;
static int fails = 0;
#define CHECK(c) do{ if(!(c)){ std::printf("FAIL: %s (line %d)\n", #c, __LINE__); ++fails; } }while(0)
static bool near(float a, float b) { return std::fabs(a - b) < 1e-3f; }
int main() {
  Track t{0, Prop::X, Ease::Linear, {{0, 0}, {2, 10}}};
  CHECK(near(sampleTrack(t, 1.f), 5.f)); CHECK(near(sampleTrack(t, -1.f), 0.f)); CHECK(near(sampleTrack(t, 9.f), 10.f));
  Track s{0, Prop::X, Ease::Smooth, {{0, 0}, {2, 10}}}; CHECK(near(sampleTrack(s, 1.f), 5.f)); CHECK(sampleTrack(s, 0.5f) < 2.5f);

  Cutscene c = ngame::buildIntro(); Strings str; ngame::addIntroStrings(str);
  CHECK(near(c.duration, 120.f)); CHECK(c.subs.size() == 8);
  for (size_t i = 1; i < c.subs.size(); ++i) CHECK(c.subs[i - 1].end <= c.subs[i].start);   // no overlapping subtitles
  for (auto& sc : c.subs) { CHECK(str.has(sc.key, Lang::En)); CHECK(str.has(sc.key, Lang::Ar)); }

  CutscenePlayer p; int audioFired = 0; p.play(&c, [&](const std::string&) { ++audioFired; });
  for (int i = 0; i < 30 * 30; ++i) p.update(1.f / 30.f);   // 30 s in
  CHECK(!p.finished()); CHECK(p.subtitleKey() == "intro.3"); CHECK(audioFired == 1);
  p.skip(); CHECK(p.finished()); CHECK(p.subtitleKey().empty());

  CHECK(langInfo(Lang::Ar).rtl && !langInfo(Lang::Kmr).rtl && !langInfo(Lang::Zh).rtl);
  { Strings t; t.set("k", Lang::En, "hello"); CHECK(t.get("k", Lang::Tr) == "hello"); }    // falls back to English
  CHECK(str.get("nope", Lang::En) == "nope");                            // missing key visible
  for (auto l : {Lang::Kmr, Lang::Zh, Lang::Tr}) CHECK(str.missing(l) == 0);

  // Camera: clamp, pan, zoom keeps the point under the fingers fixed.
  { Camera2D cam; cam.clamp(); cam.x = 50; cam.clamp(); float wx = cam.toWorldX(300); cam.zoomAt(1.5f, 300); CHECK(near(cam.toWorldX(300), wx));
    cam.panPixels(-1e6f); CHECK(near(cam.x, cam.worldMax - cam.visibleWidth())); cam.panPixels(1e6f); CHECK(near(cam.x, 0)); cam.zoom = 0.01f; cam.clamp(); CHECK(cam.visibleWidth() <= 200.01f); }
  // Gestures: tap, pan, pinch.
  { GestureRecognizer g; std::vector<Gesture> out;
    g.feed({1, 100, 100, TouchEvent::Down}, out); g.feed({1, 101, 100, TouchEvent::Up}, out); CHECK(out.size() == 1 && out[0].type == Gesture::Tap);
    out.clear(); g.feed({1, 100, 100, TouchEvent::Down}, out); g.feed({1, 150, 100, TouchEvent::Move}, out); g.feed({1, 170, 100, TouchEvent::Move}, out); g.feed({1, 170, 100, TouchEvent::Up}, out);
    CHECK(out.size() == 2 && out[0].type == Gesture::Pan && near(out[0].dx, 50) && near(out[1].dx, 20));
    out.clear(); g.feed({1, 100, 100, TouchEvent::Down}, out); g.feed({2, 200, 100, TouchEvent::Down}, out); g.feed({2, 300, 100, TouchEvent::Move}, out);
    CHECK(out.size() == 1 && out[0].type == Gesture::Pinch && near(out[0].scale, 2.f)); g.feed({1, 100, 100, TouchEvent::Up}, out); g.feed({2, 300, 100, TouchEvent::Up}, out); CHECK(out.size() == 1); }
  // HUD: tap on the second button buys a Swordsman.
  { ngame::Rect r = ngame::buyButton(1, 960, 540); Gesture tap{Gesture::Tap, r.x + 5, r.y + 5, 0, 1}; auto u = ngame::tapToBuy(tap, 960, 540); CHECK(u && *u == ngame::UnitType::Swordsman);
    Gesture miss{Gesture::Tap, 400, 100, 0, 1}; CHECK(!ngame::tapToBuy(miss, 960, 540)); }
  // Batching: 500 same-texture sprites = 1 draw call; texture switches split runs.
  { size_t drawn = 0; BatchRenderer br([&](uint32_t, const Quad*, size_t n) { drawn += n; });
    br.begin(960, 540); for (int i = 0; i < 500; ++i) br.sprite(0, i, 0, 4, 4, 0xFFFFFFFF); br.end(); CHECK(br.drawCalls() == 1 && drawn == 500);
    br.begin(960, 540); br.sprite(0, 0, 0, 1, 1, 0); br.sprite(1, 0, 0, 1, 1, 0); br.sprite(0, 0, 0, 1, 1, 0); br.end(); CHECK(br.drawCalls() == 3); }
  // Render a 100-unit battle: draw calls stay at 1 and the frame is not blank.
  { ngame::Battle b; b.initMap(); for (int i = 0; i < 50; ++i) { b.spawn(ngame::UnitType::Swordsman, 0, 20 + i * 0.6f); b.spawn(ngame::UnitType::Archer, 1, 150 + i * 0.6f); }
    Camera2D cam; cam.zoom = cam.minZoom(); cam.clamp(); SoftSurface surf(960, 540); surf.clear(0x000000FF);
    BatchRenderer br([&](uint32_t, const Quad* q, size_t n) { for (size_t i = 0; i < n; ++i) surf.fill(q[i]); });
    ngame::renderBattle(b, cam, br); CHECK(br.drawCalls() == 1); CHECK(br.quadCount() > 300); CHECK(surf.countNot(0x000000FF) > 400000); }
  std::printf("missing translations: zh=%zu tr=%zu kmr=%zu of %zu\n", str.missing(Lang::Zh), str.missing(Lang::Tr), str.missing(Lang::Kmr), str.size());
  std::puts(fails ? "ENGINE TESTS FAILED" : "ENGINE TESTS PASSED");
  return fails;
}
