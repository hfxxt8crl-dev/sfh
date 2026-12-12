// C API between the C++ game core (simulation, AI, story timeline, strings) and the Swift renderer/UI.
// Rule: everything that is *drawn* (sprites, camera, HUD, text) lives in Swift; everything that is *simulated* lives in C++.
#ifndef NGE1_CAPI_H
#define NGE1_CAPI_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct NGEGame NGEGame;
enum { NGE_PHASE_INTRO = 0, NGE_PHASE_PLAY = 1, NGE_PHASE_OVER = 2, NGE_PHASE_MENU = 3 };
enum { NGE_LANG_EN = 0, NGE_LANG_AR = 1, NGE_LANG_KMR = 2, NGE_LANG_ZH = 3, NGE_LANG_TR = 4 };
enum { NGE_EV_BUY = 0, NGE_EV_ATTACK = 1, NGE_EV_DEATH = 2, NGE_EV_STATUE_HIT = 3, NGE_EV_ABILITY = 4, NGE_EV_VICTORY = 5 };
enum { NGE_WEATHER_CLEAR = 0, NGE_WEATHER_RAIN = 1, NGE_WEATHER_FOG = 2, NGE_WEATHER_SNOW = 3, NGE_WEATHER_STORM = 4 };
// type: 0 Miner, 1 Swordsman, 2 Archer, 3 Knight, 4 Musketeer, 5 Hero. hero: -1 or 0..5 (Dara, Rizgar, Sorana, Halim, Lin, Tomris). buff: 0 none, 1 banner, 2 formation, 3 charge, 4 whirl.
typedef struct { int32_t id, type, team, state, moving, hero, buff; float x, hpFrac, sinceAttack; /* <0 = not attacking */ } NGEUnit;
// flag bit0 = ranged attack; x = where it happened (attacker / unit / hero), tx = target position (same as x for non-attacks); hero = hero id or -1
typedef struct { int32_t kind, type, team, flag, hero; float x, tx; } NGEEvent;
typedef struct {
  float statueX0, statueX1, mineX0, mineX1, statueHp0, statueHp1, time, introTime;
  float heroCd, heroCdMax, hillX0, hillX1, timeLeft;
  int32_t gold, enemyGold, winner, phase, heroAlive, heroId, weather, level, objective, wave, bestWave;
} NGEState;

NGEGame* nge_create(void);
void nge_destroy(NGEGame*);
void nge_restart(NGEGame*);                                  // new match, skips the intro
void nge_update(NGEGame*, double dtSeconds);                 // advance intro or simulation (fixed 30 Hz inside)
void nge_state(NGEGame*, NGEState* out);
int32_t nge_units(NGEGame*, NGEUnit* out, int32_t capacity); // returns number written
int32_t nge_buy(NGEGame*, int32_t unitType);                 // player (team 0); 1 = bought
int32_t nge_cast(NGEGame*);                                  // player hero ability; 1 = cast
void nge_set_hero(NGEGame*, int32_t heroId);                 // applies from the next match
int32_t nge_selected_hero(NGEGame*);
void nge_reset_progress(NGEGame*);                           // erases wins, choices and best wave (keeps the language); marks the save dirty
void nge_set_difficulty(NGEGame*, int32_t level);            // 0 easy, 1 normal, 2 hard (next match)
void nge_set_weather(NGEGame*, int32_t weather);
int32_t nge_poll_events(NGEGame*, NGEEvent* out, int32_t capacity); // drains audio/VFX events
// Save data: Swift stores the bytes (e.g. Documents/save.bin); C++ validates them.
int32_t nge_save_export(NGEGame*, uint8_t* out, int32_t capacity); // bytes written, or 0 if capacity too small
int32_t nge_save_import(NGEGame*, const uint8_t* data, int32_t length); // 1 = loaded, 0 = rejected (state unchanged)
int32_t nge_save_dirty(NGEGame*);                            // 1 once after progress changed
int32_t nge_battles_won(NGEGame*);
void nge_skip_intro(NGEGame*);
// Campaign: 105 main battles (7 chapters x 15) + 60 side missions. Objectives: 0 destroy, 1 survive, 2 defend, 3 assassinate, 4 final siege.
int32_t nge_hero_info(int32_t hero, int32_t field);          // 0 hp, 1 damage, 2 range x10, 3 speed x10, 4 ability cooldown (s), 5 armour
int32_t nge_level_count(void);
int32_t nge_level_unlocked(NGEGame*, int32_t level);
int32_t nge_level_won(NGEGame*, int32_t level);
int32_t nge_level_chapter(int32_t level);
int32_t nge_level_objective(int32_t level);
int32_t nge_level_is_side(int32_t level);
int32_t nge_level_is_boss(int32_t level);
int32_t nge_next_level(NGEGame*);                            // first unwon main level
// Story: decisions after the bosses of chapters 1, 2, 4, 6 (answers 1 Crown, 2 Covenant, 3 Ashes) decide the ending.
int32_t nge_decision_pending(NGEGame*);                      // decision index (0..3) for the level just won, or -1
int32_t nge_decide(NGEGame*, int32_t decision, int32_t option);   // option 1..3; 1 = accepted
int32_t nge_choice(NGEGame*, int32_t decision);              // 0 = unanswered
int32_t nge_ending(NGEGame*);                                // 0 Crown, 1 Covenant, 2 Ashes; -1 until the final siege is won
void nge_set_paused(NGEGame*, int32_t paused);               // freezes the simulation (not the intro)
int32_t nge_is_paused(NGEGame*);
int32_t nge_tutorial_step(NGEGame*);                         // first run of level 1 only: 0 buy miner, 1 buy swordsman, 2 build army, 3 cast hero, 4 destroy statue; -1 = off
int32_t nge_survival_unlocked(NGEGame*);                     // after the first chapter boss
int32_t nge_start_survival(NGEGame*);                        // endless waves; the best wave is saved
int32_t nge_language(NGEGame*);
void nge_open_menu(NGEGame*);                                // level select (phase MENU)
int32_t nge_start_level(NGEGame*, int32_t level);            // 1 = started (must be unlocked)
int32_t nge_unit_cost(int32_t unitType);
float nge_intro_alpha(NGEGame*, int32_t scene);              // cinematic layer values (0..1), scene 0..7
float nge_intro_scale(NGEGame*, int32_t scene);
void nge_set_language(NGEGame*, int32_t lang);
int32_t nge_language_is_rtl(NGEGame*);
const char* nge_text(NGEGame*, const char* key);             // UTF-8, valid until the next nge_text/nge_subtitle call
const char* nge_subtitle(NGEGame*);                          // current cinematic subtitle ("" if none)
#ifdef __cplusplus
}
#endif
#endif
