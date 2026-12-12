#pragma once
// DEV-ONLY software preview of the Swift renderer's layout (used to verify art + layout on Linux).
// The shipped renderer is ios/Renderer.swift; keep both in sync.
#include <nge1/camera.hpp>
#include <nge1/platform.hpp>
#include "battle.hpp"
namespace ngame {
void renderBattle(const Battle& b, const nge1::Camera2D& cam, nge1::IRenderer2D& r);
}
