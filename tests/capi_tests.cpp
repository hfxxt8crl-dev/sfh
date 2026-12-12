#include "capi.h"
#include <cstdio>
#include <cstring>
#include <initializer_list>
static int fails = 0;
#define CHECK(c) do{ if(!(c)){ std::printf("FAIL: %s (line %d)\n", #c, __LINE__); ++fails; } }while(0)
int main() {
  NGEGame* g = nge_create(); NGEState s; nge_state(g, &s); CHECK(s.phase == NGE_PHASE_INTRO);
  for (int i = 0; i < 30 * 30; ++i) nge_update(g, 1.0 / 30.0);                 // 30 s into the cinematic
  CHECK(std::strlen(nge_subtitle(g)) > 0); CHECK(nge_intro_alpha(g, 2) > 0.5f);
  nge_set_language(g, NGE_LANG_AR); CHECK(nge_language_is_rtl(g) == 1); CHECK(std::strcmp(nge_text(g, "unit.3"), "فارس") == 0);
  nge_set_language(g, NGE_LANG_KMR); CHECK(nge_language_is_rtl(g) == 0);
  CHECK(nge_buy(g, 1) == 0);                                                   // cannot buy during the cinematic
  nge_skip_intro(g); nge_state(g, &s); CHECK(s.phase == NGE_PHASE_MENU);
  CHECK(nge_level_count() == 165); CHECK(nge_level_unlocked(g, 0) == 1 && nge_level_unlocked(g, 1) == 0); CHECK(nge_start_level(g, 1) == 0);   // locked
  CHECK(nge_start_level(g, 0) == 1); nge_state(g, &s); CHECK(s.phase == NGE_PHASE_PLAY && s.gold == 300 && s.level == 0);
  CHECK(nge_buy(g, 1) == 1); nge_state(g, &s); CHECK(s.gold == 200);
  NGEUnit u[64]; int n = nge_units(g, u, 64); CHECK(n == 6);                   // 2+2 miners, the player hero, the new swordsman
  int heroes = 0; for (int i = 0; i < n; ++i) heroes += u[i].hero >= 0; CHECK(heroes == 1);
  NGEEvent ev[32]; int ne = nge_poll_events(g, ev, 32); CHECK(ne >= 1 && ev[0].kind == NGE_EV_BUY); CHECK(nge_poll_events(g, ev, 32) == 0);   // drained
  for (int i = 0; i < 30 * 700 && s.phase == NGE_PHASE_PLAY; ++i) { nge_update(g, 1.0 / 30.0); nge_state(g, &s); }
  CHECK(s.phase == NGE_PHASE_OVER && s.winner >= 0);
  CHECK(nge_buy(g, 5) == 0);                                                  // heroes cannot be bought
  nge_restart(g); nge_state(g, &s); CHECK(s.phase == NGE_PHASE_PLAY && s.winner < 0 && s.gold == 300);
  // Winning a match records progress; hero + weather + save round trip.
  nge_set_difficulty(g, 0); nge_set_hero(g, 2); nge_set_weather(g, NGE_WEATHER_RAIN); nge_restart(g); nge_state(g, &s);
  CHECK(s.heroId == 2 && s.heroAlive == 1 && s.level == 0);
  CHECK(nge_save_dirty(g) == 1); CHECK(nge_save_dirty(g) == 0);
  for (int i = 0; i < 30 * 900 && s.phase == NGE_PHASE_PLAY; ++i) {
    if (i % 60 == 0) { for (int t : {3, 1, 2, 4}) if (nge_buy(g, t)) break; }
    if (i % 30 == 0) nge_cast(g);
    nge_update(g, 1.0 / 30.0); nge_state(g, &s);
  }
  CHECK(s.phase == NGE_PHASE_OVER && s.winner == 0); CHECK(nge_battles_won(g) == 1); CHECK(nge_level_won(g, 0) == 1 && nge_level_unlocked(g, 1) == 1 && nge_next_level(g) == 1);
  uint8_t blob[128]; int len = nge_save_export(g, blob, 128); CHECK(len > 0); CHECK(nge_save_export(g, blob, 8) == 0);
  NGEGame* g2 = nge_create(); CHECK(nge_save_import(g2, blob, len) == 1); CHECK(nge_battles_won(g2) == 1);
  blob[20] ^= 0xFF; CHECK(nge_save_import(g2, blob, len) == 0); CHECK(nge_battles_won(g2) == 1);   // rejected, state unchanged
  nge_restart(g2); nge_state(g2, &s); CHECK(s.heroId == 2); nge_destroy(g2);
  // Fresh profile: a win flips the dirty flag exactly once.
  { NGEGame* f = nge_create(); nge_skip_intro(f); nge_set_difficulty(f, 0); CHECK(nge_start_level(f, 0) == 1); NGEState fs; nge_state(f, &fs);
    for (int i = 0; i < 30 * 900 && fs.phase == NGE_PHASE_PLAY; ++i) { if (i % 60 == 0) { for (int t : {3, 1, 2, 4}) if (nge_buy(f, t)) break; } if (i % 30 == 0) nge_cast(f); nge_update(f, 1.0 / 30.0); nge_state(f, &fs); }
    CHECK(fs.phase == NGE_PHASE_OVER && fs.winner == 0); CHECK(nge_save_dirty(f) == 1); CHECK(nge_save_dirty(f) == 0); nge_destroy(f); }
  // Tutorial walks through the first level exactly once; pause freezes the world.
  { NGEGame* f = nge_create(); nge_skip_intro(f); CHECK(nge_tutorial_step(f) == -1); CHECK(nge_start_level(f, 0) == 1); NGEState fs;
    CHECK(nge_tutorial_step(f) == 0); CHECK(nge_buy(f, 0) == 1); CHECK(nge_tutorial_step(f) == 1); CHECK(nge_buy(f, 1) == 1); CHECK(nge_tutorial_step(f) == 2);
    nge_set_paused(f, 1); nge_state(f, &fs); float t0 = fs.time; CHECK(nge_is_paused(f) == 1); for (int i = 0; i < 90; ++i) nge_update(f, 1.0 / 30.0); nge_state(f, &fs); CHECK(fs.time == t0); CHECK(nge_buy(f, 1) == 0); CHECK(nge_cast(f) == 0);
    nge_set_paused(f, 0); for (int i = 0; i < 3000 && nge_tutorial_step(f) == 2; ++i) { nge_update(f, 1.0 / 30.0); if (i % 10 == 0) nge_buy(f, 1); }
    CHECK(nge_tutorial_step(f) == 3); for (int i = 0; i < 400 && nge_cast(f) == 0; ++i) nge_update(f, 1.0 / 30.0); CHECK(nge_tutorial_step(f) == 4);
    nge_destroy(f); }
  // Settings: hero choice is readable; resetting erases progress but keeps the language.
  { NGEGame* f = nge_create(); nge_set_hero(f, 4); CHECK(nge_selected_hero(f) == 4); nge_set_language(f, NGE_LANG_AR); uint8_t sv[128]; int n2 = nge_save_export(f, sv, 128); CHECK(n2 > 0);
    nge_reset_progress(f); CHECK(nge_selected_hero(f) == 0 && nge_language(f) == NGE_LANG_AR && nge_battles_won(f) == 0 && nge_save_dirty(f) == 1); nge_destroy(f); }
  CHECK(nge_hero_info(0, 0) == 450 && nge_hero_info(3, 4) == 25 && nge_hero_info(99, 0) > 0);
  // Survival: locked until the first chapter boss; best wave is saved when the statue falls.
  { NGEGame* f = nge_create(); nge_skip_intro(f); CHECK(nge_survival_unlocked(f) == 0 && nge_start_survival(f) == 0);
    CHECK(nge_language(f) == NGE_LANG_EN); nge_set_language(f, NGE_LANG_TR); CHECK(nge_language(f) == NGE_LANG_TR);
    nge_destroy(f); }
  nge_destroy(g); std::puts(fails ? "CAPI TESTS FAILED" : "CAPI TESTS PASSED"); return fails;
}
