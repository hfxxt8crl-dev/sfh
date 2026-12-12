#include "capi.h"
#include "campaign.hpp"
#include "story.hpp"
#include <cstdio>
#include <cstring>
#include <vector>
using namespace ngame;
static int fails = 0;
#define CHECK(c) do{ if(!(c)){ std::printf("FAIL: %s (line %d)\\n", #c, __LINE__); ++fails; } }while(0)
int main() {
  // decisions sit on chapter bosses (levels 14, 29, 59, 89)
  CHECK(decisionAfterLevel(14) == 0 && decisionAfterLevel(29) == 1 && decisionAfterLevel(59) == 2 && decisionAfterLevel(89) == 3 && decisionAfterLevel(3) == -1);
  for (int d = 0; d < kDecisions; ++d) CHECK(levelDef(decisionLevel(d)).boss);
  { SaveData s; CHECK(!decisionPending(s, 14)); s.markWon(14); CHECK(decisionPending(s, 14)); s.choices[0] = 2; CHECK(!decisionPending(s, 14)); }
  // endings: majority wins, ties go to the latest answer among the tied options
  { SaveData s; s.choices[0] = 1; s.choices[1] = 1; s.choices[2] = 2; s.choices[3] = 3; CHECK(endingFor(s) == EndCrown); }
  { SaveData s; s.choices[0] = 3; s.choices[1] = 3; s.choices[2] = 3; s.choices[3] = 2; CHECK(endingFor(s) == EndAshes); }
  { SaveData s; s.choices[0] = 1; s.choices[1] = 2; s.choices[2] = 1; s.choices[3] = 2; CHECK(endingFor(s) == EndCovenant); }    // 2-2 tie: the last answer decides
  { SaveData s; s.choices[0] = 2; s.choices[1] = 1; s.choices[2] = 2; s.choices[3] = 1; CHECK(endingFor(s) == EndCrown); }
  { SaveData s; CHECK(endingFor(s) == EndCovenant); }                                                                         // nothing answered: the default
  // choices change the final siege
  { SaveData a, b, c; for (int i = 0; i < 4; ++i) { a.choices[i] = 2; b.choices[i] = 1; c.choices[i] = 3; }
    auto start = [](const SaveData& s) { Battle bt; bt.initMap(); SimpleAI ai; LevelRunner r; r.start(bt, ai, levelDef(kFinalLevel), &s); return bt; };
    Battle ba = start(a), bb = start(b), bc = start(c), bn; { SaveData none; bn = start(none); }
    CHECK(ba.gold[0] == bn.gold[0] + 600); CHECK(bb.statueHp[0] == bn.statueHp[0] + 1600); CHECK(bc.statueHp[1] == bn.statueHp[1] - 1600); }
  // save: choices persist; impossible values are rejected
  { SaveData s; s.choices[2] = 3; auto bytes = serialize(s); SaveData r; CHECK(deserialize(bytes.data(), bytes.size(), r) && r.choices[2] == 3);
    SaveData bad; bad.choices[1] = 9; auto bb = serialize(bad); SaveData t; CHECK(!deserialize(bb.data(), bb.size(), t)); }
  // C API flow
  { NGEGame* g = nge_create(); nge_skip_intro(g); CHECK(nge_decision_pending(g) == -1 && nge_ending(g) == -1);
    CHECK(nge_decide(g, 0, 2) == 0);                                                             // cannot answer before beating the boss
    CHECK(std::strlen(nge_text(g, "dec.0.prompt")) > 10 && std::strlen(nge_text(g, "title")) > 3);
    for (int l = 0; l < 4; ++l) { char k[32]; std::snprintf(k, sizeof k, "dec.%d.prompt", l); for (int lang = 0; lang < 5; ++lang) { nge_set_language(g, lang); CHECK(std::strcmp(nge_text(g, k), k) != 0); } }
    for (int lang = 0; lang < 5; ++lang) { nge_set_language(g, lang); for (int e = 0; e < 3; ++e) { char k[32]; std::snprintf(k, sizeof k, "end.%d.text", e); CHECK(std::strcmp(nge_text(g, k), k) != 0); std::snprintf(k, sizeof k, "end.%d.title", e); CHECK(std::strcmp(nge_text(g, k), k) != 0); } for (int c = 0; c < 6; ++c) { char k[32]; std::snprintf(k, sizeof k, "epi.%d", c); CHECK(std::strcmp(nge_text(g, k), k) != 0); } }
    nge_destroy(g); }
  // ---- robustness: hostile / corrupt save data must never crash or change state ----
  { NGEGame* g = nge_create(); SaveData s; s.markWon(0); auto good = serialize(s); uint32_t x = 2463534242u; auto rnd = [&]() { x ^= x << 13; x ^= x >> 17; x ^= x << 5; return x; };
    int accepted = 0;
    for (int i = 0; i < 20000; ++i) {                                                   // random mutations of a valid blob + pure noise
      std::vector<uint8_t> b = good; int flips = 1 + rnd() % 4; for (int f = 0; f < flips; ++f) b[rnd() % b.size()] ^= (uint8_t)(1u << (rnd() % 8));
      if (b != good) accepted += nge_save_import(g, b.data(), (int)b.size());        // two flips of the same bit cancel out, so skip unchanged blobs
      std::vector<uint8_t> n(rnd() % 80); for (auto& v : n) v = (uint8_t)rnd(); accepted += nge_save_import(g, n.data(), (int)n.size());
    }
    CHECK(accepted == 0);                                                                // the checksum rejects every single mutation
    CHECK(nge_save_import(g, nullptr, 0) == 0 && nge_save_import(g, good.data(), -5) == 0 && nge_save_import(g, good.data(), (int)good.size()) == 1 && nge_battles_won(g) == 1);
    nge_destroy(g); }
  // ---- robustness: nonsense API arguments are ignored ----
  { NGEGame* g = nge_create(); nge_skip_intro(g); CHECK(nge_start_level(g, -1) == 0 && nge_start_level(g, 99999) == 0 && nge_buy(g, -3) == 0 && nge_buy(g, 77) == 0);
    nge_set_language(g, 99); nge_set_weather(g, -1); nge_set_hero(g, 42); nge_set_difficulty(g, 9); NGEUnit u[1]; NGEEvent ev[1];
    CHECK(nge_units(g, u, 0) == 0 && nge_poll_events(g, ev, 0) == 0); CHECK(std::strlen(nge_text(g, "no.such.key")) > 0); CHECK(nge_level_chapter(-4) == 0);
    for (int i = 0; i < 100; ++i) nge_update(g, 1.0); nge_destroy(g); }
  std::puts(fails ? "STORY TESTS FAILED" : "STORY TESTS PASSED"); return fails;
}
