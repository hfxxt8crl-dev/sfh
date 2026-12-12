#pragma once
#include "battle.hpp"
namespace ngame {
enum class Difficulty : uint8_t { Easy, Normal, Hard };
// Scripted opponent: economy first, then an army that counter-picks what the player fields. Hard also uses its hero ability.
struct SimpleAI {
  uint8_t team = 1; float interval = 3.0f; float timer = 0; int step = 0; int maxArmy = 40; int minMiners = 4; bool counters = true, useHero = true;
  void setDifficulty(Difficulty d);
  void tick(Battle& b, float dt);
};
}
