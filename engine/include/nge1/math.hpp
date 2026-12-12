#pragma once
namespace nge1 {
struct Vec2 { float x{}, y{}; };
inline float absf(float v) { return v < 0 ? -v : v; }
}
