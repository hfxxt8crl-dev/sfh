#pragma once
#include <nge1/ecs.hpp>
#include <nge1/math.hpp>
#include "units.hpp"
#include <vector>
#include <cstdint>
namespace ngame {
enum class Weather : uint8_t { Clear, Rain, Fog, Snow, Storm };
enum EventKind : uint8_t { EvBuy, EvAttack, EvDeath, EvStatueHit, EvAbility, EvVictory };
struct Event { uint8_t kind, type, team, flag; int8_t hero; float x, tx; };   // flag bit0: ranged attack
enum BuffKind : uint8_t { BuffNone, BuffBanner, BuffFormation, BuffCharge, BuffWhirl };

struct Body { float x; };
struct Health { int hp; };
struct Unit {
  UnitType type; uint8_t team; float cd; uint8_t state = 0; float timer = 0; int carry = 0; bool moving = false;
  int8_t hero = -1; float buffT = 0; uint8_t buff = BuffNone;
};
struct Battle {
  nge1::Registry reg; nge1::Pool<Body> bodies; nge1::Pool<Health> hp; nge1::Pool<Unit> units;
  int gold[2] = {500, 500};
  // Map mode: statues, mines, miners gather gold, first statue destroyed ends the match.
  bool useMap = false; float time = 0; int winner = -1;
  float statueX[2] = {5.f, 195.f}, mineX[2] = {28.f, 172.f}; int statueHp[2] = {2000, 2000};
  static constexpr int kStatueMaxHp = 2000; int statueMax[2] = {2000, 2000};
  // Terrain & weather
  Weather weather = Weather::Clear; float hillX0 = -1, hillX1 = -1;
  // Heroes (one per team)
  nge1::Entity heroEnt[2] = {nge1::kNull, nge1::kNull}; int heroId[2] = {-1, -1}; float heroCd[2] = {0, 0};
  // Events for audio/VFX; the platform layer drains them each frame.
  std::vector<Event> events; uint32_t rng = 12345u;

  void initMap();
  float spawnX(uint8_t team) const { return statueX[team] + (team == 0 ? 3.f : -3.f); }
  nge1::Entity spawn(UnitType t, uint8_t team, float x);
  bool spawnHero(uint8_t team, int heroId);
  bool buy(uint8_t team, UnitType t, float spawnX);
  bool buy(uint8_t team, UnitType t) { return buy(team, t, spawnX(team)); }
  bool castHero(uint8_t team);
  UnitStats statsOf(const Unit& u) const;
  bool inHill(float x) const { return x >= hillX0 && x <= hillX1; }
  void tick(float dt);
  int alive(uint8_t team) const;
  int count(uint8_t team, UnitType t) const;
  uint64_t hash() const;
private:
  void emit(EventKind k, UnitType t, uint8_t team, float x = 0, float tx = 0, bool ranged = false, int hero = -1) { if (events.size() < 1024) events.push_back({k, (uint8_t)t, team, (uint8_t)(ranged ? 1 : 0), (int8_t)hero, x, tx}); }
  uint32_t nextRand() { rng ^= rng << 13; rng ^= rng >> 17; rng ^= rng << 5; return rng; }
  void damage(nge1::Entity e, int amount);
};
}
