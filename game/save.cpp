#include "save.hpp"
#include <cstring>
namespace ngame {
static uint32_t fnv(const uint8_t* d, size_t n) { uint32_t h = 2166136261u; for (size_t i = 0; i < n; ++i) h = (h ^ d[i]) * 16777619u; return h; }
std::vector<uint8_t> serialize(const SaveData& s) {
  std::vector<uint8_t> o = {'N', 'G', 'E', '1', (uint8_t)(kSaveVersion & 255), (uint8_t)(kSaveVersion >> 8), s.chapter, s.language, s.selectedHero, s.heroMask};
  o.insert(o.end(), s.choices, s.choices + 8); o.insert(o.end(), s.won, s.won + 32);
  o.push_back((uint8_t)(s.bestSurvivalWave & 255)); o.push_back((uint8_t)(s.bestSurvivalWave >> 8));
  uint32_t c = fnv(o.data(), o.size()); for (int i = 0; i < 4; ++i) o.push_back((uint8_t)(c >> (8 * i)));
  return o;
}
bool deserialize(const uint8_t* d, size_t n, SaveData& out) {
  const size_t kSize = 10 + 8 + 32 + 2 + 4; if (!d || n != kSize || std::memcmp(d, "NGE1", 4) != 0) return false;
  uint32_t want = 0; for (int i = 0; i < 4; ++i) want |= (uint32_t)d[n - 4 + i] << (8 * i); if (fnv(d, n - 4) != want) return false;
  uint16_t ver = (uint16_t)(d[4] | (d[5] << 8)); if (ver == 0 || ver > kSaveVersion) return false;
  SaveData s; s.chapter = d[6]; s.language = d[7]; s.selectedHero = d[8]; s.heroMask = d[9];
  if (s.chapter < 1 || s.chapter > 7 || s.language > 4 || s.selectedHero >= 6) return false;                 // reject impossible values
  std::memcpy(s.choices, d + 10, 8); for (int i = 0; i < 8; ++i) if (s.choices[i] > 3) return false; std::memcpy(s.won, d + 18, 32); s.bestSurvivalWave = (uint16_t)(d[50] | (d[51] << 8));
  out = s; return true;
}
}
