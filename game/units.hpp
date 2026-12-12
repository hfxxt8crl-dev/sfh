#pragma once
#include <cstdint>
namespace ngame {
enum class UnitType : uint8_t { Miner, Swordsman, Archer, Knight, Musketeer, Hero, Count };
enum class DamageType : uint8_t { Slash, Pierce, Blunt, Shot };
struct UnitStats {
  const char* name; int hp; int damage; DamageType dtype;
  int armor;
  float range, speed, cooldown; int cost;
};
const UnitStats& stats(UnitType t);
constexpr int kBuyable = 5;                 // Miner..Musketeer can be bought; Hero is spawned per match
constexpr int kHeroCount = 6;               // playable: Dara, Rizgar, Sorana, Halim, Lin, Tomris
constexpr int kHeroTotal = 8;               // + bosses: Evelin (6), the Black Prince (7)
const UnitStats& heroStats(int heroId);
float heroCooldown(int heroId);
int computeDamage(const UnitStats& atk, const UnitStats& def);
}
