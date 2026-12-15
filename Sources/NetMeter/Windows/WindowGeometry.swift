import Foundation
import CoreGraphics

/// Geometry shared by restoration and docking; independent of live AppKit windows.
enum WindowGeometry {
    static func touching(_ a: CGRect, _ b: CGRect, tolerance: CGFloat = 1) -> Bool {
        snapOffset(a, b, threshold: tolerance) != nil
    }

    // The returned translation joins one pair of outer edges, preserving the
    // perpendicular offset unless their corners are already near each other.
    static func snapOffset(_ a: NSRect, _ b: NSRect, threshold: CGFloat = 18) -> NSPoint? {
        var choices: [NSPoint] = []
        if min(a.maxY, b.maxY) - max(a.minY, b.minY) > 25 {
            let alignY = [b.minY - a.minY, b.maxY - a.maxY].min { abs($0) < abs($1) } ?? 0
            for dx in [b.minX - a.maxX, b.maxX - a.minX] where abs(dx) <= threshold {
                choices.append(NSPoint(x: dx, y: abs(alignY) <= threshold ? alignY : 0))
            }
        }
        if min(a.maxX, b.maxX) - max(a.minX, b.minX) > 25 {
            let alignX = [b.minX - a.minX, b.maxX - a.maxX].min { abs($0) < abs($1) } ?? 0
            for dy in [b.minY - a.maxY, b.maxY - a.minY] where abs(dy) <= threshold {
                choices.append(NSPoint(x: abs(alignX) <= threshold ? alignX : 0, y: dy))
            }
        }
        return choices.min { hypot($0.x, $0.y) < hypot($1.x, $1.y) }
    }

    static func validLinks(_ links: [[String]], frames: [String: CGRect]) -> [[String]] {
        links.filter { link in
            guard link.count == 2, link[0] != link[1],
                  let a = frames[link[0]], let b = frames[link[1]] else { return false }
            return touching(a, b)
        }
    }

    static func bestScreen(for frame: CGRect, screens: [CGRect]) -> CGRect? {
        guard var best = screens.first else { return nil }
        func area(_ screen: CGRect) -> CGFloat {
            let intersection = screen.intersection(frame)
            return intersection.isNull ? 0 : intersection.width * intersection.height
        }
        var bestArea = area(best)
        for screen in screens.dropFirst() {
            let candidate = area(screen)
            if candidate > bestArea { best = screen; bestArea = candidate }
        }
        return best
    }
}
