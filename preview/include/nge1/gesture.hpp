#pragma once
#include <nge1/platform.hpp>
#include <cmath>
#include <vector>
namespace nge1 {
struct Gesture { enum Type { Pan, Pinch, Tap } type; float x, y, dx, scale; };
// Turns raw touches into pan / pinch-zoom / tap, so game code never handles raw touch events.
class GestureRecognizer {
public:
  void feed(const TouchEvent& e, std::vector<Gesture>& out) {
    if (e.phase == TouchEvent::Down) {
      touches_.push_back({e.id, e.x, e.y, e.x, e.y, false});
      if (touches_.size() == 2) { pinching_ = true; lastDist_ = dist(); }
      if (touches_.size() == 1) pinching_ = false;
      return;
    }
    auto it = find(e.id); if (it == touches_.end()) return;
    if (e.phase == TouchEvent::Move) {
      if (touches_.size() == 2 && pinching_) {
        it->x = e.x; it->y = e.y; float d = dist();
        if (lastDist_ > 1.f && d > 1.f) out.push_back({Gesture::Pinch, (touches_[0].x + touches_[1].x) * 0.5f, 0, 0, d / lastDist_});
        lastDist_ = d;
      } else if (touches_.size() == 1) {
        float tx = e.x - it->sx, ty = e.y - it->sy;
        if (!it->moved && std::sqrt(tx * tx + ty * ty) > 8.f) { it->moved = true; out.push_back({Gesture::Pan, e.x, e.y, tx, 1}); }
        else if (it->moved) out.push_back({Gesture::Pan, e.x, e.y, e.x - it->x, 1});
        it->x = e.x; it->y = e.y;
      }
    } else if (e.phase == TouchEvent::Up) {
      if (touches_.size() == 1 && !it->moved && !pinching_) out.push_back({Gesture::Tap, e.x, e.y, 0, 1});
      touches_.erase(it);
      if (touches_.empty()) pinching_ = false;
    }
  }
private:
  struct T { int id; float x, y, sx, sy; bool moved; };
  std::vector<T> touches_; bool pinching_ = false; float lastDist_ = 0;
  std::vector<T>::iterator find(int id) { for (auto i = touches_.begin(); i != touches_.end(); ++i) if (i->id == id) return i; return touches_.end(); }
  float dist() const { float dx = touches_[0].x - touches_[1].x, dy = touches_[0].y - touches_[1].y; return std::sqrt(dx * dx + dy * dy); }
};
}
