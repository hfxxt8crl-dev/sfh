#pragma once
#include <nge1/platform.hpp>
#include <functional>
#include <vector>
namespace nge1 {
// Convention: the bottom-right texel block of the atlas is solid white, so plain colour quads use it.
constexpr float kSolidU = 1022.f / 1024.f, kSolidV = 3966.f / 3968.f;
struct Quad { uint32_t tex; float x, y, w, h; uint32_t rgba; float u0 = kSolidU, v0 = kSolidV, u1 = kSolidU, v1 = kSolidV; };
// Collects sprites in draw order and flushes consecutive same-texture runs as one draw call.
class BatchRenderer : public IRenderer2D {
public:
  using Flush = std::function<void(uint32_t tex, const Quad*, size_t)>;
  explicit BatchRenderer(Flush f) : flush_(std::move(f)) {}
  void begin(float w, float h) override { quads_.clear(); drawCalls_ = 0; w_ = w; h_ = h; }
  void sprite(uint32_t tex, float x, float y, float w, float h, uint32_t rgba) override { quads_.push_back({tex, x, y, w, h, rgba}); }
  void spriteUV(uint32_t tex, float x, float y, float w, float h, float u0, float v0, float u1, float v1, uint32_t rgba) override { quads_.push_back({tex, x, y, w, h, rgba, u0, v0, u1, v1}); }
  void end() override {
    size_t i = 0;
    while (i < quads_.size()) {
      size_t j = i; while (j < quads_.size() && quads_[j].tex == quads_[i].tex) ++j;
      if (flush_) flush_(quads_[i].tex, &quads_[i], j - i);
      ++drawCalls_; i = j;
    }
  }
  int drawCalls() const { return drawCalls_; }
  size_t quadCount() const { return quads_.size(); }
  float width() const { return w_; } float height() const { return h_; }
private:
  Flush flush_; std::vector<Quad> quads_; int drawCalls_ = 0; float w_ = 0, h_ = 0;
};
}
