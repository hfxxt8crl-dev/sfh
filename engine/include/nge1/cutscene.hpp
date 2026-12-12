#pragma once
#include <cstdint>
#include <functional>
#include <string>
#include <vector>
namespace nge1 {
// Timeline-driven cutscenes: keyframed sprite properties, subtitle cues, audio cues.
enum class Prop : uint8_t { X, Y, Scale, Rotation, Alpha };
enum class Ease : uint8_t { Linear, Smooth };
struct Key { float t, v; };
struct Track { uint32_t target; Prop prop; Ease ease; std::vector<Key> keys; };
struct SubCue { float start, end; std::string key; };   // key into the string table
struct AudioCue { float t; std::string id; };
struct Cutscene {
  float duration = 0;
  std::vector<Track> tracks; std::vector<SubCue> subs; std::vector<AudioCue> audio;
};

inline float sampleTrack(const Track& tr, float t) {
  if (tr.keys.empty()) return 0.f;
  if (t <= tr.keys.front().t) return tr.keys.front().v;
  if (t >= tr.keys.back().t) return tr.keys.back().v;
  for (size_t i = 1; i < tr.keys.size(); ++i) {
    const Key& a = tr.keys[i - 1]; const Key& b = tr.keys[i];
    if (t <= b.t) {
      float u = (t - a.t) / (b.t - a.t);
      if (tr.ease == Ease::Smooth) u = u * u * (3.f - 2.f * u);
      return a.v + (b.v - a.v) * u;
    }
  }
  return tr.keys.back().v;
}

class CutscenePlayer {
public:
  using AudioFn = std::function<void(const std::string&)>;
  void play(const Cutscene* c, AudioFn onAudio = {}) { cs_ = c; t_ = 0; done_ = !c; fn_ = std::move(onAudio); fired_ = 0; }
  void update(float dt) {
    if (!cs_ || done_) return;
    t_ += dt;
    while (fired_ < cs_->audio.size() && cs_->audio[fired_].t <= t_) { if (fn_) fn_(cs_->audio[fired_].id); ++fired_; }
    if (t_ >= cs_->duration) { t_ = cs_->duration; done_ = true; }
  }
  void skip() { if (cs_) { t_ = cs_->duration; done_ = true; } }   // player tapped skip
  bool finished() const { return done_; }
  float time() const { return t_; }
  std::string subtitleKey() const {
    if (!cs_ || done_) return {};
    for (auto& s : cs_->subs) if (t_ >= s.start && t_ < s.end) return s.key;
    return {};
  }
  float value(uint32_t target, Prop p, float def = 0.f) const {
    if (!cs_) return def;
    for (auto& tr : cs_->tracks) if (tr.target == target && tr.prop == p) return sampleTrack(tr, t_);
    return def;
  }
private:
  const Cutscene* cs_ = nullptr; float t_ = 0; bool done_ = true; AudioFn fn_; size_t fired_ = 0;
};
}
