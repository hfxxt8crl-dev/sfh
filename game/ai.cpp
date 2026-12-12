#include "ai.hpp"
namespace ngame {
static const UnitType kBuild[] = {
  UnitType::Swordsman, UnitType::Swordsman, UnitType::Archer, UnitType::Knight,
  UnitType::Swordsman, UnitType::Musketeer, UnitType::Archer, UnitType::Knight, UnitType::Swordsman, UnitType::Archer};
void SimpleAI::setDifficulty(Difficulty d) {
  switch (d) {
    case Difficulty::Easy:   interval = 4.8f; maxArmy = 18; minMiners = 3; counters = false; useHero = false; break;
    case Difficulty::Normal: interval = 3.2f; maxArmy = 30; minMiners = 4; counters = true;  useHero = false; break;
    case Difficulty::Hard:   interval = 2.2f; maxArmy = 45; minMiners = 6; counters = true;  useHero = true;  break;
  }
}
// Rock-paper-scissors from the balance matrix: Sword>Knight>Archer>Sword, Musketeer>Knight, Archer/Sword>Musketeer.
static UnitType counterTo(const Battle& b, uint8_t foe, UnitType fallback) {
  int sw = b.count(foe, UnitType::Swordsman), ar = b.count(foe, UnitType::Archer), kn = b.count(foe, UnitType::Knight), mu = b.count(foe, UnitType::Musketeer);
  int top = std::max(std::max(sw, ar), std::max(kn, mu)); if (top < 3) return fallback;
  if (top == kn) return UnitType::Swordsman;          // cheap swords beat knights
  if (top == ar) return UnitType::Knight;             // plate shrugs off arrows
  if (top == sw) return UnitType::Archer;             // archers shred swords
  return UnitType::Swordsman;                         // rush the slow gunners
}
void SimpleAI::tick(Battle& b, float dt) {
  if (b.winner >= 0) return;
  if (useHero && b.heroEnt[team] != nge1::kNull && b.heroCd[team] <= 0) {            // cast when the fight is close to the hero
    float hx = b.bodies.get(b.heroEnt[team]).x; for (auto e : b.units.entities()) if (b.units.get(e).team != team && nge1::absf(b.bodies.get(e).x - hx) < 12.f) { b.castHero(team); break; }
  }
  timer += dt; if (timer < interval) return; timer = 0;
  if (b.count(team, UnitType::Miner) < minMiners && b.buy(team, UnitType::Miner)) return;
  if (b.alive(team) >= maxArmy + b.count(team, UnitType::Miner)) return;
  UnitType t = kBuild[step % (sizeof(kBuild) / sizeof(kBuild[0]))];
  if (counters) t = counterTo(b, 1 - team, t);
  if (b.buy(team, t)) ++step;
}
}
