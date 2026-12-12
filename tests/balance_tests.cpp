// Cost-normalised duel matrix: every buyable combat unit must win some matchups and lose others.
#include "battle.hpp"
#include <cstdio>
using namespace ngame;
static int fails = 0;
#define CHECK(c) do{ if(!(c)){ std::printf("FAIL: %s (line %d)\n", #c, __LINE__); ++fails; } }while(0)
// +1 = a wins, -1 = b wins, 0 = draw. Armies of equal total cost start 40 apart.
static int duel(UnitType a, UnitType b, int budget = 1800) {
  Battle bt; int na = budget / stats(a).cost, nb = budget / stats(b).cost;
  for (int i = 0; i < na; ++i) bt.spawn(a, 0, 20.f - i * 0.3f);
  for (int i = 0; i < nb; ++i) bt.spawn(b, 1, 60.f + i * 0.3f);
  for (int i = 0; i < 30 * 240 && bt.alive(0) && bt.alive(1); ++i) bt.tick(1.f / 30.f);
  if (bt.alive(0) && !bt.alive(1)) return 1; if (bt.alive(1) && !bt.alive(0)) return -1; return 0;
}
int main() {
  const UnitType T[] = {UnitType::Swordsman, UnitType::Archer, UnitType::Knight, UnitType::Musketeer}; const char* N[] = {"Sword", "Archer", "Knight", "Musket"};
  int wins[4] = {}, losses[4] = {};
  std::printf("%-8s", ""); for (auto n : N) std::printf("%-8s", n); std::printf("\n");
  for (int i = 0; i < 4; ++i) {
    std::printf("%-8s", N[i]);
    for (int j = 0; j < 4; ++j) {
      if (i == j) { std::printf("%-8s", "-"); continue; }
      int r = duel(T[i], T[j]); int r2 = -duel(T[j], T[i]);        // run both orders so spawn side cannot decide it
      int v = (r + r2) > 0 ? 1 : (r + r2) < 0 ? -1 : 0; std::printf("%-8s", v > 0 ? "WIN" : v < 0 ? "lose" : "draw");
      if (v > 0) ++wins[i]; if (v < 0) ++losses[i];
    }
    std::printf("\n");
  }
  for (int i = 0; i < 4; ++i) { CHECK(wins[i] >= 1); CHECK(losses[i] >= 1); }
  std::puts(fails ? "BALANCE TESTS FAILED" : "BALANCE TESTS PASSED"); return fails;
}
