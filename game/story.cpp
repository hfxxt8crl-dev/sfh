#include "story.hpp"
#include "campaign.hpp"
#include <algorithm>
namespace ngame {
static const int kLevels[kDecisions] = {14, 29, 59, 89};
int decisionAfterLevel(int level) { for (int d = 0; d < kDecisions; ++d) if (kLevels[d] == level) return d; return -1; }
int decisionLevel(int d) { return d >= 0 && d < kDecisions ? kLevels[d] : -1; }
bool decisionPending(const SaveData& s, int level) { int d = decisionAfterLevel(level); return d >= 0 && s.isWon(level) && s.choices[d] == 0; }
int endingFor(const SaveData& s) {
  int n[4] = {0, 0, 0, 0}; for (int d = 0; d < kDecisions; ++d) if (s.choices[d] >= 1 && s.choices[d] <= 3) ++n[s.choices[d]];
  int best = 0; for (int o = 1; o <= 3; ++o) best = std::max(best, n[o]);
  for (int d = kDecisions - 1; d >= 0; --d) if (s.choices[d] >= 1 && s.choices[d] <= 3 && n[s.choices[d]] == best) return s.choices[d] - 1;
  return EndCovenant;
}
}
