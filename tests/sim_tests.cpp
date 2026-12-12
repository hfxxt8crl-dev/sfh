#include "battle.hpp"
#include "ai.hpp"
#include "save.hpp"
#include <nge1/loop.hpp>
#include <cstdio>
using namespace ngame;
static int fails = 0;
#define CHECK(c) do{ if(!(c)){ std::printf("FAIL: %s (line %d)\n", #c, __LINE__); ++fails; } }while(0)

static Battle run(UnitType a, int na, UnitType b, int nb, int steps = 6000) {
  Battle bt;
  for (int i = 0; i < na; ++i) bt.spawn(a, 0, 0.f + i * 0.5f);
  for (int i = 0; i < nb; ++i) bt.spawn(b, 1, 60.f + i * 0.5f);
  for (int i = 0; i < steps && bt.alive(0) && bt.alive(1); ++i) bt.tick(1.f / 30.f);
  return bt;
}
int main() {
  CHECK(run(UnitType::Swordsman, 8, UnitType::Archer, 8).hash() == run(UnitType::Swordsman, 8, UnitType::Archer, 8).hash());
  { auto r = run(UnitType::Archer, 6, UnitType::Knight, 2); CHECK(r.alive(1) > 0 && r.alive(0) == 0); }
  { auto r = run(UnitType::Musketeer, 4, UnitType::Knight, 2); CHECK(r.alive(0) > 0 && r.alive(1) == 0); }
  { auto r = run(UnitType::Knight, 2, UnitType::Swordsman, 6); CHECK(r.alive(0) > 0); }
  { Battle b; CHECK(b.buy(0, UnitType::Knight, 0)); CHECK(!b.buy(0, UnitType::Knight, 0)); CHECK(b.gold[0] == 50); }
  { nge1::FixedLoop l; int n = 0; for (int i = 0; i < 100; ++i) l.advance(0.01, [&](float){ ++n; }); CHECK(n >= 29 && n <= 31); }
  // Map mode: miners gather gold, AI vs AI finishes with a winner, deterministic.
  auto match = [](int seconds) {
    Battle b; b.initMap(); SimpleAI a0; a0.team = 0; SimpleAI a1; a1.team = 1; a0.setDifficulty(Difficulty::Normal); a1.setDifficulty(Difficulty::Normal);
    for (int i = 0; i < 30 * seconds && b.winner < 0; ++i) { a0.tick(b, 1.f/30.f); a1.tick(b, 1.f/30.f); b.tick(1.f/30.f); }
    return b;
  };
  { Battle b; b.initMap(); int g0 = b.gold[0]; for (int i = 0; i < 30 * 40; ++i) b.tick(1.f/30.f); CHECK(b.gold[0] > g0); }
  { auto m1 = match(900), m2 = match(900); CHECK(m1.winner >= 0); CHECK(m1.winner == m2.winner && m1.hash() == m2.hash());
    std::printf("match: winner=%d after %.0fs\n", m1.winner, m1.time); }
  { Battle b; b.initMap(); b.statueHp[1] = 10; b.spawn(UnitType::Knight, 0, 190.f); for (int i = 0; i < 300 && b.winner < 0; ++i) b.tick(1.f/30.f); CHECK(b.winner == 0); }
  // ---- heroes ----
  { Battle b; b.initMap(); b.spawnHero(0, 0); b.heroCd[0] = 0; auto sw = b.spawn(UnitType::Swordsman, 0, 20.f);
    CHECK(b.castHero(0)); CHECK(b.units.get(sw).buff == BuffBanner); CHECK(!b.castHero(0)); /* on cooldown */ }
  { Battle b; b.initMap(); b.spawnHero(0, 1); b.heroCd[0] = 0; auto foe = b.spawn(UnitType::Knight, 1, 30.f); int h = b.hp.get(foe).hp;
    CHECK(b.castHero(0)); CHECK(b.hp.get(foe).hp == h - 180); }
  { Battle b; b.initMap(); b.spawnHero(0, 3); b.heroCd[0] = 0; nge1::Entity f[3]; for (int i = 0; i < 3; ++i) f[i] = b.spawn(UnitType::Swordsman, 1, 40.f + i);
    CHECK(b.castHero(0)); for (auto e : f) CHECK(b.hp.get(e).hp == 100 - 90); }
  { Battle b; b.initMap(); b.spawnHero(0, 1); b.heroCd[0] = 0; CHECK(!b.castHero(0)); /* Rizgar needs a target in range */ }
  // ---- weather & terrain ----
  { Battle clear, fog; fog.weather = Weather::Fog;
    for (auto* b : {&clear, &fog}) { b->spawn(UnitType::Archer, 0, 0.f); b->spawn(UnitType::Knight, 1, 11.5f); b->tick(1.f / 30.f); }
    CHECK(clear.hp.get(1).hp < 200); CHECK(fog.hp.get(1).hp == 200); }                       // fog cuts archer range below 11.5
  { Battle a, b; b.weather = Weather::Rain; int da = 0, db = 0;
    for (int i = 0; i < 200; ++i) { Battle x, y; y.weather = Weather::Rain; y.rng = 99u + i; for (auto* z : {&x, &y}) { z->spawn(UnitType::Musketeer, 0, 0.f); z->spawn(UnitType::Knight, 1, 5.f); z->tick(1.f / 30.f); }
      da += 200 - x.hp.get(1).hp; db += 200 - y.hp.get(1).hp; }
    CHECK(db < da); CHECK(db > da / 2); }                                                      // wet powder: fewer hits, not zero
  { Battle b; b.hillX0 = 10; b.hillX1 = 20; b.spawn(UnitType::Archer, 0, 15.f); b.spawn(UnitType::Knight, 1, 30.f); b.tick(1.f / 30.f); CHECK(b.hp.get(1).hp < 200); }   // 13*1.25 = 16.25 >= 15
  { Battle b; b.weather = Weather::Snow; b.spawn(UnitType::Swordsman, 0, 0.f); b.spawn(UnitType::Knight, 1, 50.f); b.tick(1.f); CHECK(b.bodies.get(0).x < 3.2f); }
  // ---- events ----
  { Battle b; b.initMap(); b.events.clear(); b.buy(0, UnitType::Swordsman); CHECK(b.events.size() == 1 && b.events[0].kind == EvBuy); }
  // ---- AI difficulty ----
  auto matchWith = [](Difficulty d0, Difficulty d1, int seconds) {
    Battle b; b.initMap(); b.spawnHero(0, 0); b.spawnHero(1, 3); SimpleAI a0, a1; a0.team = 0; a1.team = 1; a0.setDifficulty(d0); a1.setDifficulty(d1);
    for (int i = 0; i < 30 * seconds && b.winner < 0; ++i) { a0.tick(b, 1.f/30.f); a1.tick(b, 1.f/30.f); b.tick(1.f/30.f); }
    return b; };
  { auto b = matchWith(Difficulty::Easy, Difficulty::Hard, 900); CHECK(b.winner == 1); std::printf("hard vs easy: winner=%d at %.0fs\n", b.winner, b.time); CHECK(b.time < 600); }
  { auto b = matchWith(Difficulty::Hard, Difficulty::Easy, 900); CHECK(b.winner == 0); }
  { auto b = matchWith(Difficulty::Normal, Difficulty::Normal, 900); CHECK(b.winner >= 0); std::printf("normal vs normal: %.0fs\n", b.time); }
  // A player who spams the best counter-less army (swordsmen only) should still lose to a Hard AI.
  { Battle b; b.initMap(); SimpleAI hard; hard.team = 1; hard.setDifficulty(Difficulty::Hard);
    for (int i = 0; i < 30 * 900 && b.winner < 0; ++i) { if (i % 90 == 0) b.buy(0, UnitType::Swordsman); hard.tick(b, 1.f/30.f); b.tick(1.f/30.f); }
    CHECK(b.winner == 1); }
  // ---- save ----
  { SaveData s; s.chapter = 3; s.selectedHero = 2; s.language = 4; s.markWon(0); s.markWon(77); s.markWon(255); s.choices[1] = 2; s.bestSurvivalWave = 31;
    auto bytes = serialize(s); SaveData r; CHECK(deserialize(bytes.data(), bytes.size(), r));
    CHECK(r.chapter == 3 && r.selectedHero == 2 && r.language == 4 && r.isWon(77) && r.isWon(255) && !r.isWon(78) && r.wonCount() == 3 && r.choices[1] == 2 && r.bestSurvivalWave == 31);
    auto bad = bytes; bad[12] ^= 1; SaveData t; CHECK(!deserialize(bad.data(), bad.size(), t));      // tampered
    CHECK(!deserialize(bytes.data(), bytes.size() - 1, t)); bad = bytes; bad[0] = 'X'; CHECK(!deserialize(bad.data(), bad.size(), t));
    SaveData evil; evil.selectedHero = 9; auto eb = serialize(evil); CHECK(!deserialize(eb.data(), eb.size(), t)); }   // valid checksum, impossible value
  std::puts(fails ? "TESTS FAILED" : "ALL TESTS PASSED");
  return fails;
}
