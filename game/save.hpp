#pragma once
#include <cstdint>
#include <cstddef>
#include <vector>
namespace ngame {
// Versioned, checksummed save blob. The platform layer (Swift) only stores/loads the bytes.
struct SaveData {
  uint8_t chapter = 1, language = 0, selectedHero = 0, heroMask = 1;     // heroMask: bit i = hero i unlocked
  uint8_t choices[8] = {0, 0, 0, 0, 0, 0, 0, 0};                         // story decisions (one slot per chapter)
  uint8_t won[32] = {0};                                                 // bitset: 256 battles
  uint16_t bestSurvivalWave = 0;
  bool isWon(int battle) const { return battle >= 0 && battle < 256 && (won[battle >> 3] >> (battle & 7)) & 1; }
  void markWon(int battle) { if (battle >= 0 && battle < 256) won[battle >> 3] |= (uint8_t)(1 << (battle & 7)); }
  int wonCount() const { int n = 0; for (int i = 0; i < 256; ++i) n += isWon(i); return n; }
};
constexpr uint16_t kSaveVersion = 1;
std::vector<uint8_t> serialize(const SaveData& s);
bool deserialize(const uint8_t* data, size_t len, SaveData& out);        // false on bad magic, version or checksum
}
