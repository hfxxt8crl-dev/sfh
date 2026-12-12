#pragma once
#include "ai.hpp"
#include "battle.hpp"
#include "save.hpp"
#include <vector>
namespace ngame {
enum class Objective : uint8_t { Destroy, Survive, Defend, Assassinate, FinalSiege, Endless };
struct Wave { float t; UnitType type; uint8_t count; };
struct LevelDef {
  int id = 0, chapter = 0; bool side = false; Objective obj = Objective::Destroy; float duration = 0;   // duration: Survive/Defend length
  Weather weather = Weather::Clear; bool hill = false; Difficulty diff = Difficulty::Normal;
  int startGold = 300, enemyHero = -1, requires_ = -1; bool boss = false; std::vector<Wave> waves;
};
constexpr int kChapters = 7, kBattlesPerChapter = 15, kMainLevels = kChapters * kBattlesPerChapter;   // 105
constexpr int kSideLevels = 60, kLevelCount = kMainLevels + kSideLevels;                                 // 165
constexpr int kFinalLevel = kMainLevels - 1;
constexpr int kSurvivalLevel = kLevelCount;                    // endless mode, unlocked after the first chapter boss
const LevelDef& levelDef(int id);                              // deterministic; ids outside range clamp to level 0
bool levelUnlocked(const SaveData& s, int id);                 // main: previous won; side: its required main level won
int firstUnwon(const SaveData& s);                             // next main level to play

// Applies a level to a fresh battle and runs its scripted waves / objective each tick.
struct LevelRunner {
  const LevelDef* def = nullptr; size_t next = 0; float t = 0; bool heroSeen = false; int wave = 0;   // wave: endless mode counter
  void start(Battle& b, SimpleAI& ai, const LevelDef& d, const SaveData* save = nullptr);   // save: story choices shape the final siege
  void tick(Battle& b, float dt);
  float timeLeft() const { return def && def->duration > 0 ? (def->duration - t > 0 ? def->duration - t : 0) : 0; }
};
}
