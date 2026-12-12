#pragma once
#include "batch.hpp"
#include <algorithm>
#include <cstdio>
#include <string>
#include <vector>
namespace nge1 {
// CPU rasterizer used for headless tests and desktop preview (colour 0xRRGGBBAA, tex ignored).
class SoftSurface {
public:
  SoftSurface(int w, int h) : w_(w), h_(h), px_(size_t(w) * h, 0x000000FFu) {}
  void setTexture(const unsigned char* rgba, int w, int h) { tw_ = w; th_ = h; tex_.resize(size_t(w) * h); for (size_t i = 0; i < tex_.size(); ++i) tex_[i] = (uint32_t(rgba[i*4]) << 24) | (uint32_t(rgba[i*4+1]) << 16) | (uint32_t(rgba[i*4+2]) << 8) | rgba[i*4+3]; }
  void clear(uint32_t c) { std::fill(px_.begin(), px_.end(), c); }
  void fill(const Quad& q) {
    int x0 = std::max(0, (int)q.x), y0 = std::max(0, (int)q.y);
    int x1 = std::min(w_, (int)(q.x + q.w)), y1 = std::min(h_, (int)(q.y + q.h));
    if (q.w <= 0 || q.h <= 0) return;
    for (int y = y0; y < y1; ++y) for (int x = x0; x < x1; ++x) {
      uint32_t src = q.rgba;
      if (!tex_.empty()) {                                      // nearest-neighbour atlas sample, multiplied by the tint
        float fx = (x + 0.5f - q.x) / q.w, fy = (y + 0.5f - q.y) / q.h;
        int tx = std::clamp((int)((q.u0 + (q.u1 - q.u0) * fx) * tw_), 0, tw_ - 1), ty = std::clamp((int)((q.v0 + (q.v1 - q.v0) * fy) * th_), 0, th_ - 1);
        uint32_t t = tex_[size_t(ty) * tw_ + tx];
        auto m = [&](int sh) { return ((t >> sh) & 255) * ((q.rgba >> sh) & 255) / 255; };
        src = (m(24) << 24) | (m(16) << 16) | (m(8) << 8) | m(0);
      }
      unsigned a = src & 0xFF; if (!a) continue;
      uint32_t& d = px_[size_t(y) * w_ + x];
      if (a == 255) { d = src | 0xFF; continue; }
      auto mix = [&](int sh) { unsigned s = (src >> sh) & 255, t2 = (d >> sh) & 255; return (s * a + t2 * (255 - a)) / 255; };
      d = (mix(24) << 24) | (mix(16) << 16) | (mix(8) << 8) | 0xFF;
    }
  }
  bool writePPM(const std::string& path) const {
    FILE* f = std::fopen(path.c_str(), "wb"); if (!f) return false;
    std::fprintf(f, "P6\n%d %d\n255\n", w_, h_);
    for (uint32_t p : px_) { unsigned char c[3] = {(unsigned char)(p >> 24), (unsigned char)(p >> 16), (unsigned char)(p >> 8)}; std::fwrite(c, 1, 3, f); }
    std::fclose(f); return true;
  }
  int w() const { return w_; } int h() const { return h_; }
  uint32_t at(int x, int y) const { return px_[size_t(y) * w_ + x]; }
  size_t countNot(uint32_t c) const { size_t n = 0; for (auto p : px_) n += (p != c); return n; }
private:
  int w_, h_; std::vector<uint32_t> px_; std::vector<uint32_t> tex_; int tw_ = 0, th_ = 0;
};
}
