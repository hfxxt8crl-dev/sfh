#pragma once
#include <nge1/gesture.hpp>
#include "units.hpp"
#include <optional>
namespace ngame {
struct Rect { float x, y, w, h; bool hit(float px, float py) const { return px >= x && px < x + w && py >= y && py < y + h; } };
constexpr int kBuyButtons = 5;   // Miner, Swordsman, Archer, Knight, Musketeer
inline Rect buyButton(int i, float viewW, float viewH) {
  float h = 76, gap = 8, w = (viewW - gap * (kBuyButtons + 1)) / kBuyButtons;
  return {gap + i * (w + gap), viewH - h - gap, w, h};
}
// A tap on a buy button -> the unit to buy.
inline std::optional<UnitType> tapToBuy(const nge1::Gesture& g, float viewW, float viewH) {
  if (g.type != nge1::Gesture::Tap) return std::nullopt;
  for (int i = 0; i < kBuyButtons; ++i) if (buyButton(i, viewW, viewH).hit(g.x, g.y)) return (UnitType)i;
  return std::nullopt;
}
}
