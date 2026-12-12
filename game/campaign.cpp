#include "campaign.hpp"
#include <algorithm>
namespace ngame {
static LevelDef make(int id) {
  LevelDef d; d.id = id; d.side = id >= kMainLevels;
  int ch, k;
  if (!d.side) { ch = id / kBattlesPerChapter; k = id % kBattlesPerChapter; }
  else { int j = id - kMainLevels; ch = j * kChapters / kSideLevels; k = (j * 5 + 3) % kBattlesPerChapter; }
  d.chapter = ch;
  static const Weather W[kChapters][4] = {
    {Weather::Clear, Weather::Fog, Weather::Clear, Weather::Fog}, {Weather::Snow, Weather::Clear, Weather::Snow, Weather::Fog},
    {Weather::Clear, Weather::Rain, Weather::Clear, Weather::Rain}, {Weather::Rain, Weather::Storm, Weather::Clear, Weather::Rain},
    {Weather::Storm, Weather::Clear, Weather::Storm, Weather::Clear}, {Weather::Fog, Weather::Rain, Weather::Fog, Weather::Clear},
    {Weather::Rain, Weather::Fog, Weather::Storm, Weather::Snow}};
  d.weather = W[ch][k % 4]; d.hill = (k % 3) != 0;
  // objective pattern inside a chapter; the last battle is a boss fight
  if (d.side) { static const Objective S[4] = {Objective::Survive, Objective::Defend, Objective::Assassinate, Objective::Destroy}; d.obj = S[(id - kMainLevels) % 4]; }
  else if (k == 4 || k == 9) d.obj = Objective::Survive; else if (k == 7 || k == 12) d.obj = Objective::Defend;
  else if (k == 2 || k == 10) d.obj = Objective::Assassinate; else d.obj = Objective::Destroy;
  d.boss = !d.side && k == 14;
  int rank = ch * 3 + k / 5;                                                    // 0..20 difficulty rank
  d.diff = rank < 3 ? Difficulty::Easy : rank < 10 ? Difficulty::Normal : Difficulty::Hard;
  if (d.side) d.diff = (Difficulty)std::min(2, (int)(ch + 1) / 3);
  d.startGold = (d.obj == Objective::Survive || d.obj == Objective::Defend) ? 450 : 300;
  d.enemyHero = (k >= 5 || d.obj == Objective::Assassinate || d.side) ? (ch * 3 + k) % kHeroCount : -1;
  if (d.boss) d.enemyHero = ch == 3 ? 6 : ch == 6 ? 7 : (ch + 2) % kHeroCount;
  if (d.obj == Objective::Assassinate && d.enemyHero < 0) d.enemyHero = (ch + 1) % kHeroCount;
  if (d.side) d.requires_ = std::min(kMainLevels - 2, ch * kBattlesPerChapter + (id - kMainLevels) % kBattlesPerChapter);
  // unit pool unlocks by chapter: swords/archers -> knights -> musketeers
  std::vector<UnitType> pool = {UnitType::Swordsman, UnitType::Archer};
  if (ch >= 1) pool.push_back(UnitType::Knight); if (ch >= 3) pool.push_back(UnitType::Musketeer);
  if (d.obj == Objective::Survive || d.obj == Objective::Defend) {
    d.duration = 150.f + 12.f * ch + (d.obj == Objective::Defend ? 30.f : 0.f);
    int waves = (int)(d.duration / 20.f);
    for (int w = 0; w < waves; ++w) {
      UnitType t = pool[(w + k) % pool.size()]; int n = 2 + ch + w / 2; if (t == UnitType::Knight) n = std::max(1, n / 3); if (t == UnitType::Musketeer) n = std::max(1, n / 2);
      d.waves.push_back({10.f + 20.f * w, t, (uint8_t)std::min(n, 40)});
    }
  } else d.waves.push_back({1.f, UnitType::Swordsman, (uint8_t)(2 + ch)});
  if (id == kFinalLevel) {                                                      // The Last Siege: three phases, 640+ enemy units
    d = LevelDef(); d.id = id; d.chapter = 6; d.obj = Objective::FinalSiege; d.diff = Difficulty::Hard; d.weather = Weather::Rain; d.hill = true;
    d.startGold = 900; d.enemyHero = 7; d.boss = true; d.duration = 0;
    struct P { float t0; int sw, ar, kn, mu; } phases[3] = {{5, 90, 70, 30, 0}, {150, 90, 60, 40, 60}, {300, 80, 60, 40, 80}};   // walls, plazas, throne hall
    for (auto& p : phases) for (int i = 0; i < 10; ++i) {
      d.waves.push_back({p.t0 + i * 9.f, UnitType::Swordsman, (uint8_t)(p.sw / 10)}); d.waves.push_back({p.t0 + i * 9.f + 1, UnitType::Archer, (uint8_t)(p.ar / 10)});
      if (p.kn) d.waves.push_back({p.t0 + i * 9.f + 2, UnitType::Knight, (uint8_t)(p.kn / 10)}); if (p.mu) d.waves.push_back({p.t0 + i * 9.f + 3, UnitType::Musketeer, (uint8_t)(p.mu / 10)});
    }
  }
  std::sort(d.waves.begin(), d.waves.end(), [](const Wave& a, const Wave& b) { return a.t < b.t; });
  return d;
}
const LevelDef& levelDef(int id) {
  static std::vector<LevelDef> all = [] {
    std::vector<LevelDef> v; for (int i = 0; i < kLevelCount; ++i) v.push_back(make(i));
    LevelDef e; e.id = kSurvivalLevel; e.chapter = 0; e.obj = Objective::Endless; e.diff = Difficulty::Normal; e.startGold = 450; e.weather = Weather::Clear; e.hill = true; v.push_back(e); return v; }();
  return all[id < 0 || id > kLevelCount ? 0 : id];
}
bool levelUnlocked(const SaveData& s, int id) {
  if (id == kSurvivalLevel) return s.isWon(14);
  if (id < 0 || id >= kLevelCount) return false;
  if (id == 0) return true;
  if (id < kMainLevels) return s.isWon(id - 1);
  return s.isWon(levelDef(id).requires_);
}
int firstUnwon(const SaveData& s) { for (int i = 0; i < kMainLevels; ++i) if (!s.isWon(i)) return i; return kFinalLevel; }

void LevelRunner::start(Battle& b, SimpleAI& ai, const LevelDef& d, const SaveData* save) {
  def = &d; next = 0; t = 0; heroSeen = false;
  b.weather = d.weather; if (d.hill) { b.hillX0 = 88.f; b.hillX1 = 112.f; } else b.hillX0 = b.hillX1 = -1.f;
  b.gold[0] = d.startGold; if (d.enemyHero >= 0) b.spawnHero(1, d.enemyHero);
  ai.setDifficulty(d.diff);
  if (d.obj == Objective::Survive || d.obj == Objective::Defend || d.obj == Objective::Endless) { ai.maxArmy = 0; b.statueHp[1] = b.statueMax[1] = 1000000; }
  wave = 0;   // waves only; their statue is out of reach
  if (d.obj == Objective::FinalSiege) {
    b.statueHp[1] = b.statueMax[1] = 7000; b.statueHp[0] = b.statueMax[0] = 3500; ai.maxArmy = 25;
    if (save) {                                                                  // your choices become mechanics: alliances bring gold, force brings walls, fire weakens the throne
      int n[4] = {0, 0, 0, 0}; for (int i = 0; i < 4; ++i) if (save->choices[i] <= 3) ++n[save->choices[i]];
      b.gold[0] += 150 * n[2]; b.statueHp[0] = b.statueMax[0] = 3500 + 400 * n[1]; b.statueHp[1] = b.statueMax[1] = 7000 - 400 * n[3];
    }
  }
  if (d.boss && d.obj != Objective::FinalSiege) { b.statueHp[1] = b.statueMax[1] = 3200; }
}
void LevelRunner::tick(Battle& b, float dt) {
  if (!def || b.winner >= 0) return;
  t += dt;
  while (next < def->waves.size() && def->waves[next].t <= t) {
    const Wave& w = def->waves[next++];
    for (int i = 0; i < w.count; ++i) b.spawn(w.type, 1, b.spawnX(1) - 0.35f * (i % 12) - 0.1f * (i / 12));
  }
  if (def->obj == Objective::Endless) {                                          // a new wave every 18 s, stronger each time; knights from wave 5, gunners from wave 10
    while (t >= 10.f + 18.f * wave) {
      int w = wave++, n = 3 + w + (w % 5 == 4 ? w / 2 : 0);
      b.spawn(UnitType::Swordsman, 1, b.spawnX(1)); for (int i = 1; i < n; ++i) b.spawn(i % 3 == 0 ? UnitType::Archer : UnitType::Swordsman, 1, b.spawnX(1) - 0.3f * (i % 14) - 0.1f * (i / 14));
      if (w >= 4) for (int i = 0; i < 1 + (w - 4) / 3; ++i) b.spawn(UnitType::Knight, 1, b.spawnX(1) - 5.f - 0.8f * i);
      if (w >= 9) for (int i = 0; i < 1 + (w - 9) / 3; ++i) b.spawn(UnitType::Musketeer, 1, b.spawnX(1) - 8.f - 0.8f * i);
    }
  }
  if (b.heroEnt[1] != nge1::kNull) heroSeen = true;
  if (def->obj == Objective::Assassinate && heroSeen && b.heroEnt[1] == nge1::kNull) b.winner = 0;
  if ((def->obj == Objective::Survive || def->obj == Objective::Defend) && t >= def->duration) b.winner = 0;
}
}
