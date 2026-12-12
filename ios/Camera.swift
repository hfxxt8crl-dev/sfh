import Foundation

/// Side-scroller camera. World x in world units, screen in points.
struct Camera {
    var x: Float = 0
    var zoom: Float = 1
    var viewW: Float = 960
    var viewH: Float = 540
    let worldMin: Float = 0
    let worldMax: Float = 200
    let ppu: Float = 20

    var scale: Float { ppu * zoom }
    var visibleWidth: Float { viewW / scale }
    var minZoom: Float { viewW / (ppu * (worldMax - worldMin)) }

    func toScreenX(_ wx: Float) -> Float { (wx - x) * scale }
    func toWorldX(_ sx: Float) -> Float { sx / scale + x }

    mutating func clamp() {
        zoom = min(max(zoom, minZoom), 3.0)
        x = min(max(x, worldMin), max(worldMin, worldMax - visibleWidth))
    }
    mutating func pan(pixels dx: Float) { x -= dx / scale; clamp() }
    mutating func applyZoom(by factor: Float, aroundScreenX sx: Float) {
        let wx = toWorldX(sx)
        zoom *= factor; clamp()
        x = wx - sx / scale; clamp()
    }
    mutating func center(on wx: Float) { x = wx - visibleWidth * 0.5; clamp() }
}
