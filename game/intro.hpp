#pragma once
#include <nge1/cutscene.hpp>
#include <nge1/i18n.hpp>
namespace ngame {
nge1::Cutscene buildIntro();               // opening cinematic: ~2 minutes, 9 scenes
void addIntroStrings(nge1::Strings& s);    // narration lines (5 languages; kmr/zh/tr need native review)
}
