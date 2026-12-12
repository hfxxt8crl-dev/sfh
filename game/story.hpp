#pragma once
#include "save.hpp"
namespace ngame {
// Four story decisions, asked after the bosses of chapters 1, 2, 4 and 6. Each has three answers:
// 1 = Crown (force), 2 = Covenant (alliance), 3 = Ashes (burn it down). They decide the ending and shape the final siege.
constexpr int kDecisions = 4;
enum Ending { EndCrown = 0, EndCovenant = 1, EndAshes = 2 };
int decisionAfterLevel(int level);                 // decision index asked after this boss level, or -1
int decisionLevel(int decision);                   // the boss level that triggers it
bool decisionPending(const SaveData& s, int level); // level was won and its decision is still unanswered
int endingFor(const SaveData& s);                  // majority of answers; ties go to the most recent answer among the tied options
}
