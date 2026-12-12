#pragma once
#include <array>
#include <string>
#include <unordered_map>
namespace nge1 {
// Kmr = Kurdish (Badini dialect), written in Latin (Hawar) script. Set rtl=true here to ship the Arabic-script variant instead.
enum class Lang : uint8_t { En, Ar, Kmr, Zh, Tr, Count };
struct LangInfo { const char* code; const char* name; bool rtl; };
inline const LangInfo& langInfo(Lang l) {
  static const LangInfo t[] = {
    {"en", "English", false}, {"ar", "العربية", true}, {"kmr", "Kurdî (Badînî)", false},
    {"zh", "中文", false}, {"tr", "Türkçe", false}};
  return t[(int)l];
}
class Strings {
public:
  void set(const std::string& key, Lang l, std::string text) { m_[key][(int)l] = std::move(text); }
  bool has(const std::string& key, Lang l) const {
    auto it = m_.find(key); return it != m_.end() && !it->second[(int)l].empty();
  }
  // Falls back to English, then to the key itself (so missing text is visible in-game).
  std::string get(const std::string& key, Lang l) const {
    auto it = m_.find(key); if (it == m_.end()) return key;
    if (!it->second[(int)l].empty()) return it->second[(int)l];
    if (!it->second[(int)Lang::En].empty()) return it->second[(int)Lang::En];
    return key;
  }
  size_t missing(Lang l) const { size_t n = 0; for (auto& kv : m_) if (kv.second[(int)l].empty()) ++n; return n; }
  size_t size() const { return m_.size(); }
private:
  std::unordered_map<std::string, std::array<std::string, (size_t)Lang::Count>> m_;
};
}
