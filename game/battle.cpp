#include "battle.hpp"
#include <algorithm>
namespace ngame {
static const UnitStats kStatue = {"Statue", 3000, 0, DamageType::Blunt, 4, 0, 0, 0, 0};
void Battle::initMap() {
  useMap = true; gold[0] = gold[1] = 300; winner = -1; time = 0; statueHp[0] = statueHp[1] = statueMax[0] = statueMax[1] = kStatueMaxHp;
  for (uint8_t t = 0; t < 2; ++t) { spawn(UnitType::Miner, t, spawnX(t)); spawn(UnitType::Miner, t, spawnX(t) + (t ? -1.f : 1.f)); }
}
nge1::Entity Battle::spawn(UnitType t, uint8_t team, float x) {
  auto e = reg.create();
  bodies.add(e, {x}); hp.add(e, {stats(t).hp}); units.add(e, Unit{t, team, 0.f});
  return e;
}
bool Battle::spawnHero(uint8_t team, int id) {
  if (id < 0 || id >= kHeroTotal) return false;
  auto e = spawn(UnitType::Hero, team, spawnX(team) + (team ? -2.f : 2.f));
  units.get(e).hero = (int8_t)id; hp.get(e).hp = heroStats(id).hp;
  heroEnt[team] = e; heroId[team] = id; heroCd[team] = 8.f; return true;
}
bool Battle::buy(uint8_t team, UnitType t, float x) {
  if ((int)t >= kBuyable) return false;
  int c = stats(t).cost; if (gold[team] < c) return false;
  gold[team] -= c; spawn(t, team, x); emit(EvBuy, t, team, x, x); return true;
}
UnitStats Battle::statsOf(const Unit& u) const { return u.hero >= 0 ? heroStats(u.hero) : stats(u.type); }
int Battle::alive(uint8_t team) const {
  int n = 0; for (auto e : units.entities()) if (units.get(e).team == team) ++n; return n;
}
int Battle::count(uint8_t team, UnitType t) const {
  int n = 0; for (auto e : units.entities()) { auto& u = units.get(e); if (u.team == team && u.type == t) ++n; } return n;
}
void Battle::damage(nge1::Entity e, int amount) { hp.get(e).hp -= amount; }
using XE = std::pair<float, nge1::Entity>;
// Nearest alive enemy by 1-D position using a (x, id)-sorted snapshot. Ties on distance resolve to the smaller entity id.
static nge1::Entity nearestIn(const std::vector<XE>& v, float px, const nge1::Pool<Health>& hp) {
  auto alive = [&](nge1::Entity e) { return hp.get(e).hp > 0; };
  size_t i = std::lower_bound(v.begin(), v.end(), px, [](const XE& a, float x) { return a.first < x; }) - v.begin();
  size_t r = i; while (r < v.size() && !alive(v[r].second)) ++r;
  long l = (long)i - 1; while (l >= 0 && !alive(v[l].second)) --l;
  auto leftId = [&]() { float x = v[l].first; nge1::Entity best = v[l].second; for (long k = l - 1; k >= 0 && v[k].first == x; --k) if (alive(v[k].second)) best = v[k].second; return best; };
  if (r >= v.size() && l < 0) return nge1::kNull;
  if (l < 0) return v[r].second;
  if (r >= v.size()) return leftId();
  float dr = v[r].first - px, dl = px - v[l].first;
  if (dr < dl) return v[r].second; if (dl < dr) return leftId();
  return std::min(v[r].second, leftId());
}
static float stepToward(float x, float target, float speed, float dt) {
  float d = target - x, m = speed * dt; if (nge1::absf(d) <= m) return target; return x + (d > 0 ? m : -m);
}
// ---- hero abilities (one per hero; the player triggers theirs, the AI triggers its own) ----
bool Battle::castHero(uint8_t team) {
  nge1::Entity h = heroEnt[team]; if (h == nge1::kNull || !units.has(h) || heroCd[team] > 0) return false;
  int id = heroId[team]; float hx = bodies.get(h).x; uint8_t en = 1 - team;
  auto allies = [&](float r, BuffKind k, float dur) { for (auto e : units.entities()) { auto& u = units.get(e); if (u.team == team && nge1::absf(bodies.get(e).x - hx) <= r) { u.buff = k; u.buffT = dur; } } };
  auto nearestEnemy = [&](float maxR) { nge1::Entity best = nge1::kNull; float bd = maxR; for (auto e : units.entities()) { if (units.get(e).team != en) continue; float d = nge1::absf(bodies.get(e).x - hx); if (d <= bd) { bd = d; best = e; } } return best; };
  switch (id) {
    case 0: allies(18, BuffBanner, 8); break;                                                                    // Dara: Raised Banner
    case 1: { auto t = nearestEnemy(40); if (t == nge1::kNull) return false; damage(t, 180); break; }            // Rizgar: The One Shot
    case 2: { auto& u = units.get(h); u.buff = BuffCharge; u.buffT = 4; break; }                                  // Sorana: Charge
    case 3: { auto t = nearestEnemy(30); if (t == nge1::kNull) return false; float cx = bodies.get(t).x;        // Halim: Portable Cannon
              for (auto e : units.entities()) if (units.get(e).team == en && nge1::absf(bodies.get(e).x - cx) <= 6) damage(e, 90); break; }
    case 4: allies(18, BuffFormation, 8); break;                                                                 // Lin: Unbroken Formation
    case 6: { auto t = nearestEnemy(30); if (t == nge1::kNull) return false; float cx = bodies.get(t).x;       // Evelin: Barrage
              for (auto e : units.entities()) if (units.get(e).team == en && nge1::absf(bodies.get(e).x - cx) <= 8) damage(e, 120); break; }
    case 7: { allies(20, BuffBanner, 8); auto& u = units.get(h); u.buff = BuffCharge; u.buffT = 4; break; }        // Black Prince: Royal Charge
    case 5: { for (auto e : units.entities()) if (units.get(e).team == en && nge1::absf(bodies.get(e).x - hx) <= 5) damage(e, 70);
              auto& u = units.get(h); u.buff = BuffWhirl; u.buffT = 3; break; }                                  // Tomris: Whirlwind
  }
  heroCd[team] = heroCooldown(id); emit(EvAbility, UnitType::Hero, team, hx, hx, false, id); return true;
}

void Battle::tick(float dt) {
  if (useMap && winner >= 0) return;
  time += dt;
  for (int t = 0; t < 2; ++t) heroCd[t] = std::max(0.f, heroCd[t] - dt);
  std::vector<nge1::Entity> dead;
  auto ents = units.entities();  // copy: stable iteration order during tick
  std::vector<XE> byTeam[2];
  for (auto e : ents) byTeam[units.get(e).team].push_back({bodies.get(e).x, e});
  for (auto& v : byTeam) std::sort(v.begin(), v.end());
  for (auto e : ents) {
    auto& u = units.get(e); auto& b = bodies.get(e); UnitStats s = statsOf(u);
    u.cd = std::max(0.f, u.cd - dt); u.moving = false;
    if (u.buffT > 0) { u.buffT -= dt; if (u.buffT <= 0) { u.buff = BuffNone; u.buffT = 0; } }
    bool ranged = s.range > 3.f;
    float speed = s.speed * (weather == Weather::Snow ? 0.85f : weather == Weather::Storm ? 0.9f : 1.f)
                * (u.buff == BuffBanner ? 1.2f : u.buff == BuffCharge ? 1.8f : u.buff == BuffWhirl ? 1.3f : 1.f);
    float range = s.range * ((ranged && weather == Weather::Fog) ? 0.7f : 1.f) * ((s.dtype == DamageType::Shot && weather == Weather::Rain) ? 0.9f : 1.f) * ((ranged && inHill(b.x)) ? 1.25f : 1.f);
    float dmgMul = (u.buff == BuffBanner ? 1.35f : u.buff == BuffCharge ? 1.6f : 1.f) * ((ranged && weather == Weather::Storm) ? 0.75f : 1.f);
    if (useMap && u.type == UnitType::Miner) {           // economy loop: mine -> carry -> deposit
      if (u.state == 0) { b.x = stepToward(b.x, mineX[u.team], speed, dt); u.moving = true; if (b.x == mineX[u.team]) { u.state = 1; u.timer = 2.f; } }
      else if (u.state == 1) { u.timer -= dt; if (u.timer <= 0) { u.carry = 50; u.state = 2; } }
      else { b.x = stepToward(b.x, statueX[u.team], speed, dt); u.moving = true; if (nge1::absf(b.x - statueX[u.team]) < 2.f) { gold[u.team] += u.carry; u.carry = 0; u.state = 0; } }
      continue;
    }
    nge1::Entity tgt = nearestIn(byTeam[1 - u.team], b.x, hp); float best = tgt == nge1::kNull ? 1e9f : nge1::absf(bodies.get(tgt).x - b.x);
    bool hitStatue = false;
    if (useMap) {
      uint8_t en = 1 - u.team; float sd = nge1::absf(statueX[en] - b.x);
      if (tgt == nge1::kNull || sd < best) { hitStatue = true; best = sd; }
    }
    if (tgt == nge1::kNull && !hitStatue) continue;
    if (best <= range) {
      if (u.cd == 0.f) {
        emit(EvAttack, u.type, u.team, b.x, hitStatue ? statueX[1 - u.team] : bodies.get(tgt).x, ranged, u.hero);
        bool miss = (s.dtype == DamageType::Shot && weather == Weather::Rain && nextRand() % 100 < 30);   // wet powder
        if (!miss) {
          if (hitStatue) { uint8_t en = 1 - u.team; statueHp[en] -= (int)(computeDamage(s, kStatue) * dmgMul); emit(EvStatueHit, u.type, u.team, b.x, statueX[en], ranged); if (statueHp[en] <= 0) { statueHp[en] = 0; winner = u.team; emit(EvVictory, u.type, u.team, statueX[en], statueX[en]); } }
          else {
            const Unit& tu = units.get(tgt); int d = (int)(computeDamage(s, statsOf(tu)) * dmgMul);
            if (inHill(bodies.get(tgt).x)) d = d * 85 / 100;
            if (tu.buff == BuffFormation) d -= 4;
            hp.get(tgt).hp -= std::max(1, d);
          }
        }
        u.cd = s.cooldown;
      }
    } else {
      float goal = hitStatue ? statueX[1 - u.team] : bodies.get(tgt).x;
      b.x += (goal > b.x ? 1.f : -1.f) * speed * dt; u.moving = true;
    }
  }
  for (auto e : ents) if (hp.get(e).hp <= 0) dead.push_back(e);
  for (auto e : dead) {
    const Unit u = units.get(e); float dx = bodies.get(e).x; emit(EvDeath, u.type, u.team, dx, dx, false, u.hero);
    for (int t = 0; t < 2; ++t) if (heroEnt[t] == e) heroEnt[t] = nge1::kNull;
    bodies.remove(e); hp.remove(e); units.remove(e); reg.destroy(e);
  }
}
uint64_t Battle::hash() const {
  uint64_t h = 1469598103934665603ull;
  for (auto e : units.entities()) {
    h = (h ^ e) * 1099511628211ull;
    h = (h ^ (uint64_t)hp.get(e).hp) * 1099511628211ull;
    h = (h ^ (uint64_t)(int)(bodies.get(e).x * 100)) * 1099511628211ull;
  }
  h = (h ^ ((uint64_t)(uint32_t)statueHp[0] + 7919ull * (uint64_t)(uint32_t)statueHp[1] + 31ull * (uint64_t)(uint32_t)gold[0] + (uint64_t)(uint32_t)gold[1])) * 1099511628211ull;   // unsigned math: statue HP can be huge in survival levels
  return h;
}
}
