#pragma once
#include <algorithm>
namespace nge1 {
// Side-scroller camera. World x in world units; screen in pixels.
struct Camera2D {
  float x = 0, zoom = 1, viewW = 960, viewH = 540;
  float worldMin = 0, worldMax = 200, ppu = 20;           // pixels per world unit at zoom 1
  float scale() const { return ppu * zoom; }
  float visibleWidth() const { return viewW / scale(); }
  float toScreenX(float wx) const { return (wx - x) * scale(); }
  float toWorldX(float sx) const { return sx / scale() + x; }
  float minZoom() const { return viewW / (ppu * (worldMax - worldMin)); }
  void clamp() {
    zoom = std::clamp(zoom, minZoom(), 3.0f);
    x = std::clamp(x, worldMin, std::max(worldMin, worldMax - visibleWidth()));
  }
  void panPixels(float dx) { x -= dx / scale(); clamp(); }
  void zoomAt(float factor, float screenX) {          // keeps the world point under the fingers fixed
    float wx = toWorldX(screenX); zoom *= factor; clamp();
    x = wx - screenX / scale(); clamp();
  }
  void centerOn(float wx) { x = wx - visibleWidth() * 0.5f; clamp(); }
};
}
