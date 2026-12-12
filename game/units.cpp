#include "units.hpp"
namespace ngame {
static const UnitStats kTable[] = {
  {"Miner",     50, 3, DamageType::Blunt,  0,  1.0f, 3.0f, 1.0f,  50},
  {"Swordsman", 100,12, DamageType::Slash, 2,  1.2f, 3.2f, 0.8f, 100},
  {"Archer",     65,18, DamageType::Pierce,0, 13.0f, 2.8f, 1.1f, 120},
  {"Knight",    200,22, DamageType::Blunt, 10, 1.6f, 4.2f, 1.0f, 450},
  {"Musketeer",  80,75, DamageType::Shot,  0, 16.0f, 2.6f, 3.6f, 350},
  {"Hero",      450,26, DamageType::Slash, 5,  1.6f, 3.6f, 0.8f,   0},
};
static const UnitStats kHeroes[kHeroTotal] = {
  {"Dara",   450, 26, DamageType::Slash,  5,  1.6f, 3.6f, 0.8f, 0},
  {"Rizgar", 280, 55, DamageType::Pierce, 2, 18.0f, 3.0f, 1.4f, 0},
  {"Sorana", 600, 32, DamageType::Blunt, 12,  1.8f, 4.6f, 1.0f, 0},
  {"Halim",  320, 60, DamageType::Shot,   3, 14.0f, 2.6f, 3.5f, 0},
  {"Lin",    420, 22, DamageType::Pierce, 8,  2.4f, 3.2f, 0.9f, 0},
  {"Tomris", 380, 30, DamageType::Pierce, 3, 10.0f, 5.0f, 0.9f, 0},
  {"Evelin", 360, 70, DamageType::Shot,   4, 15.0f, 2.6f, 3.2f, 0},
  {"Black Prince", 700, 34, DamageType::Slash, 12, 1.8f, 4.0f, 0.8f, 0},
};
static const float kHeroCd[kHeroTotal] = {30, 20, 25, 25, 28, 22, 24, 26};
const UnitStats& heroStats(int id) { return kHeroes[id < 0 || id >= kHeroTotal ? 0 : id]; }
float heroCooldown(int id) { return kHeroCd[id < 0 || id >= kHeroTotal ? 0 : id]; }
const UnitStats& stats(UnitType t) { return kTable[(int)t]; }
int computeDamage(const UnitStats& a, const UnitStats& d) {
  int armor = d.armor;
  if (a.dtype == DamageType::Shot) armor /= 4;            // guns punch through plate
  else if (a.dtype == DamageType::Pierce) armor = armor * 3 / 2; // arrows weak vs plate
  else if (a.dtype == DamageType::Blunt) armor /= 2;      // maces crush armor
  int dmg = a.damage - armor;
  return dmg < 1 ? 1 : dmg;
}
}
