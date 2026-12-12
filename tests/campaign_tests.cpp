#include "campaign.hpp"
#include <chrono>
#include <cstdio>
using namespace ngame;
static int fails = 0;
#define CHECK(c) do{ if(!(c)){ std::printf("FAIL: %s (line %d)\n", #c, __LINE__); ++fails; } }while(0)
// Plays a level with a simple scripted "player" (Normal AI on team 0 with the player's hero); returns the finished battle.
struct Run { Battle b; LevelRunner r; double ms = 0; int peak = 0; };
static Run play(int id, int seconds, Difficulty playerDiff = Difficulty::Normal, int hero = 0) {
  Run run; Battle& b = run.b; b.initMap(); b.spawnHero(0, hero); SimpleAI foe; foe.team = 1; SimpleAI me; me.team = 0; me.setDifficulty(playerDiff);
  run.r.start(b, foe, levelDef(id)); auto t0 = std::chrono::steady_clock::now();
  for (int i = 0; i < 30 * seconds && b.winner < 0; ++i) {
    run.r.tick(b, 1.f / 30.f); foe.tick(b, 1.f / 30.f); me.tick(b, 1.f / 30.f); b.tick(1.f / 30.f);
    if (id == kFinalLevel) run.peak = std::max(run.peak, b.alive(0) + b.alive(1));
    if (b.heroCd[0] <= 0) b.castHero(0);
  }
  run.ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count(); return run;
}
int main() {
  // ---- structure ----
  CHECK(kLevelCount == 165 && kMainLevels == 105);
  int bosses = 0, sides = 0, surv = 0, assass = 0; for (int i = 0; i < kLevelCount; ++i) { auto& d = levelDef(i); bosses += d.boss; sides += d.side; surv += d.obj == Objective::Survive; assass += d.obj == Objective::Assassinate; CHECK(d.chapter >= 0 && d.chapter < kChapters); }
  CHECK(bosses == 7 + 0); CHECK(sides == 60); CHECK(surv > 10 && assass > 10);       // the last chapter's boss level is the final siege (also flagged boss)
  CHECK(levelDef(kFinalLevel).obj == Objective::FinalSiege); CHECK(levelDef(14).boss && levelDef(0).chapter == 0 && levelDef(104).chapter == 6);
  int finalUnits = 0; for (auto& w : levelDef(kFinalLevel).waves) finalUnits += w.count; std::printf("final siege: %d scripted enemy units\n", finalUnits); CHECK(finalUnits >= 600);
  // ---- unlocking ----
  { SaveData s; CHECK(levelUnlocked(s, 0) && !levelUnlocked(s, 1) && !levelUnlocked(s, 105)); s.markWon(0); CHECK(levelUnlocked(s, 1)); CHECK(firstUnwon(s) == 1);
    int req = levelDef(105).requires_; CHECK(req >= 0 && req < kMainLevels); s.markWon(req); CHECK(levelUnlocked(s, 105)); }
  // ---- every level terminates and is internally consistent ----
  int survivedOk = 0, ended = 0; double worst = 0;
  for (int i = 0; i < kLevelCount; ++i) {
    if (i == kFinalLevel) continue;
    auto r = play(i, 1200, Difficulty::Hard, i % kHeroCount); auto& d = levelDef(i); worst = std::max(worst, r.ms);
    CHECK(r.b.winner >= 0); ended += r.b.winner >= 0;
    if (d.obj == Objective::Survive || d.obj == Objective::Defend) { if (r.b.winner == 0) { ++survivedOk; CHECK(r.r.t >= d.duration - 0.1f); } }
  }
  std::printf("levels ended: %d/164, survival levels won by a Hard player: %d, slowest level sim: %.0f ms\n", ended, survivedOk, worst);
  CHECK(ended == 164);
  // ---- the final siege: 600+ units on screen at once, and it must run fast enough for a phone ----
  { auto r = play(kFinalLevel, 900, Difficulty::Hard, 0); std::printf("final siege (scripted level): winner=%d at %.0fs, peak units alive=%d\n", r.b.winner, r.b.time, r.peak); CHECK(r.b.winner >= 0); }
  // Stress test: 640 units alive at once (320 per side) must simulate well inside a phone's frame budget.
  { Battle b; b.initMap(); for (int i = 0; i < 320; ++i) { b.spawn(i % 4 == 0 ? UnitType::Archer : i % 4 == 1 ? UnitType::Knight : i % 4 == 2 ? UnitType::Swordsman : UnitType::Musketeer, 0, 30.f + i * 0.2f);
      b.spawn(i % 4 == 0 ? UnitType::Musketeer : i % 4 == 1 ? UnitType::Archer : i % 4 == 2 ? UnitType::Knight : UnitType::Swordsman, 1, 160.f - i * 0.2f); }
    int start = b.alive(0) + b.alive(1); double worst = 0, total = 0; int ticks = 0, alive150 = 0;
    for (int i = 0; i < 30 * 30; ++i) {                                         // the first 30 s: the densest fighting
      auto t0 = std::chrono::steady_clock::now(); b.tick(1.f / 30.f);
      double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - t0).count(); worst = std::max(worst, ms); total += ms; ++ticks;
      if (i == 150) alive150 = b.alive(0) + b.alive(1);
    }
    double ms = total / ticks; std::printf("stress: %d units at start, %d alive after 5s, avg %.3f ms/tick, worst %.3f ms (budget 33 ms at 30 Hz)\n", start, alive150, ms, worst);
    CHECK(alive150 >= 300); CHECK(start >= 640);
#ifdef NDEBUG
    CHECK(worst < 8.0);                                                        // timing is only meaningful in optimised builds (not under sanitizers)
#endif
  }
  // ---- determinism: replaying any level with the same inputs gives bit-identical state (needed for replays and future multiplayer) ----
  for (int i : {0, 7, 14, 29, 59, 89, 104, 120, 164}) { auto a = play(i, 400, Difficulty::Hard, i % kHeroCount), b = play(i, 400, Difficulty::Hard, i % kHeroCount); CHECK(a.b.hash() == b.b.hash() && a.b.winner == b.b.winner && a.b.time == b.b.time); }
  // ---- survival mode: endless, ever-stronger waves; ends only when your statue falls ----
  { Battle b; b.initMap(); SimpleAI foe; foe.team = 1; LevelRunner r; r.start(b, foe, levelDef(kSurvivalLevel)); SaveData s; CHECK(!levelUnlocked(s, kSurvivalLevel)); s.markWon(14); CHECK(levelUnlocked(s, kSurvivalLevel));
    int lastWave = 0, peak = 0; for (int i = 0; i < 30 * 1800 && b.winner < 0; ++i) { r.tick(b, 1.f / 30.f); foe.tick(b, 1.f / 30.f); b.tick(1.f / 30.f); peak = std::max(peak, b.alive(1)); lastWave = r.wave; }
    std::printf("survival: idle player fell at wave %d after %.0fs (peak enemies %d)\n", lastWave, b.time, peak); CHECK(b.winner == 1); CHECK(lastWave >= 2); }
  { Battle b; b.initMap(); b.spawnHero(0, 0); SimpleAI me; me.team = 0; me.setDifficulty(Difficulty::Hard); SimpleAI foe; foe.team = 1; LevelRunner r; r.start(b, foe, levelDef(kSurvivalLevel));
    for (int i = 0; i < 30 * 1800 && b.winner < 0; ++i) { r.tick(b, 1.f / 30.f); me.tick(b, 1.f / 30.f); b.tick(1.f / 30.f); if (b.heroCd[0] <= 0) b.castHero(0); }
    std::printf("survival: scripted player reached wave %d\n", r.wave); CHECK(r.wave >= 6); CHECK(b.winner == 1 || r.wave >= 90); }
  std::puts(fails ? "CAMPAIGN TESTS FAILED" : "CAMPAIGN TESTS PASSED"); return fails;
}
