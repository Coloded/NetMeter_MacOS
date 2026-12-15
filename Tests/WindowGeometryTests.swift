import Foundation
import CoreGraphics

@main struct WindowGeometryTests {
    static func main() {
        var count = 0
        func check(_ condition: Bool, _ label: String) {
            precondition(condition, label)
            count += 1
        }
        let a = CGRect(x: 0, y: 0, width: 280, height: 170)
        let right = CGRect(x: 280, y: 0, width: 280, height: 170)
        let above = CGRect(x: 0, y: 170, width: 280, height: 170)
        check(WindowGeometry.touching(a, right), "horizontal docking")
        check(WindowGeometry.touching(a, above), "vertical docking")
        check(WindowGeometry.touching(right, a), "symmetric edges")
        check(!WindowGeometry.touching(a, right.offsetBy(dx: 100, dy: 0)), "hidden window left behind")
        check(!WindowGeometry.touching(a, right.offsetBy(dx: -100, dy: 0)), "resize overlap")
        check(!WindowGeometry.touching(a, right.offsetBy(dx: 0, dy: 170)), "corner only")
        check(WindowGeometry.touching(a, right.offsetBy(dx: 0.5, dy: 0)), "rounding tolerance")
        let nearby = right.offsetBy(dx: 12, dy: 5)
        check(WindowGeometry.snapOffset(a, nearby) == CGPoint(x: 12, y: 5), "nearby edges and corners snap")
        check(!WindowGeometry.touching(a, nearby), "a nearby window is not already docked")
        let links = [["a", "b"], ["a", "c"], ["a", "missing"], ["a"], ["a", "a"]]
        let frames = ["a": a, "b": right, "c": above.offsetBy(dx: 1000, dy: 0)]
        check(WindowGeometry.validLinks(links, frames: frames) == [["a", "b"]], "keep touching links only")
        let delta = CGVector(dx: 50, dy: 60)
        let moved = frames.mapValues { $0.offsetBy(dx: delta.dx, dy: delta.dy) }
        check(WindowGeometry.validLinks([["a", "b"]], frames: moved) == [["a", "b"]], "normal group movement")
        let primary = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let second = CGRect(x: 1920, y: 0, width: 1920, height: 1080)
        check(WindowGeometry.bestScreen(for: CGRect(x: 1919, y: 100, width: 280, height: 170), screens: [primary, second]) == second, "one pixel primary overlap")
        check(WindowGeometry.bestScreen(for: a, screens: [primary, second]) == primary, "primary containment")
        check(WindowGeometry.bestScreen(for: CGRect(x: -5000, y: 0, width: 280, height: 170), screens: [primary, second]) == primary, "offscreen fallback")
        check(WindowGeometry.bestScreen(for: a, screens: []) == nil, "no screens")
        check(WindowGeometry.bestScreen(for: CGRect(x: 1780, y: 0, width: 280, height: 170), screens: [primary, second]) == primary, "tie stable")
        print("PASS \(count) window geometry assertions")
    }
}
