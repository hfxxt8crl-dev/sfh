#pragma once
namespace nge1 {
// Fixed-timestep accumulator: deterministic sim independent of frame rate.
struct FixedLoop {
  double step = 1.0 / 30.0, acc = 0;
  template <class F> void advance(double frameDt, F&& tick) {
    acc += frameDt > 0.25 ? 0.25 : frameDt;
    while (acc >= step) { tick((float)step); acc -= step; }
  }
  float alpha() const { return (float)(acc / step); }
};
}
