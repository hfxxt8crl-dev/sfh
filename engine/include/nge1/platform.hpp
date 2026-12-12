#pragma once
#include <cstdint>
namespace nge1 {
struct TouchEvent { int id; float x, y; enum Phase { Down, Move, Up } phase; };
// Platform layer: Null/Win32 for dev, iOS (UIKit + Metal) for release.
class IPlatform {
public:
  virtual ~IPlatform() = default;
  virtual bool pollEvents() = 0;       // false => quit
  virtual double now() const = 0;      // seconds
  virtual bool nextTouch(TouchEvent&) = 0;
};
class IRenderer2D {
public:
  virtual ~IRenderer2D() = default;
  virtual void begin(float w, float h) = 0;
  virtual void sprite(uint32_t tex, float x, float y, float w, float h, uint32_t rgba) = 0;
  virtual void spriteUV(uint32_t tex, float x, float y, float w, float h, float u0, float v0, float u1, float v1, uint32_t rgba) = 0;
  virtual void end() = 0;               // flushes batched draw calls
};
}
