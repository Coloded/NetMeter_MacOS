import Foundation

@main struct ResourceHistoryRegressionTests {
    static func main() {
        var assertions = 0
        func check(_ condition: @autoclosure () -> Bool, _ message: String) {
            assertions += 1
            guard condition() else { fatalError(message) }
        }
        var history: [(Double, Double)] = []
        ResourceHistory.append((2048, 4096), to: &history)
        ResourceHistory.append(nil, to: &history)
        ResourceHistory.append((8192, 1024), to: &history)
        check(history.count == 3 && history[1].0.isNaN && history[1].1.isNaN, "missing occupies time slot, not zero")
        check(ResourceHistory.segments(history.map { $0.0 }) == [[0], [2]], "resource path cannot bridge missing sample")
        check(ResourceHistory.scale(history) == 8192, "gap cannot poison autoscale")
        check(ResourceHistory.scale([(.nan, .nan)]) == 1024, "all gaps retain finite minimum scale")
        check(ResourceHistory.scale([(.nan, 16384)]) == 16384, "valid second direction scales independently")
        check(ResourceHistory.segments([1, 2, .nan, 4, 5, .infinity, 7]) == [[0, 1], [3, 4], [6]], "all nonfinite values break paths")
        for _ in 0..<70 { ResourceHistory.append(nil, to: &history) }
        check(history.count == 60 && history.allSatisfy { $0.0.isNaN }, "missing samples evict stale history")

        var cores: [[Double]] = []
        ResourceHistory.appendCores([10, 20], to: &cores)
        ResourceHistory.appendCores(nil, to: &cores)
        ResourceHistory.appendCores([30, 40], to: &cores)
        check(cores.count == 2 && cores.allSatisfy { $0.count == 3 && $0[1].isNaN }, "each core has missing slot")
        check(ResourceHistory.segments(cores[0]) == [[0], [2]], "per-core path cannot bridge missing sample")
        ResourceHistory.appendCores([], to: &cores)
        check(cores.count == 2 && cores.allSatisfy { $0.last!.isNaN }, "empty reading is unavailable, retains core history")
        for _ in 0..<70 { ResourceHistory.appendCores(nil, to: &cores) }
        check(cores.allSatisfy { $0.count == 60 && $0.allSatisfy(\.isNaN) }, "core gaps retain only 60 slots")
        ResourceHistory.appendCores([1, 2, 3], to: &cores)
        check(cores.count == 3 && cores.allSatisfy { $0.count == 1 }, "topology change cannot mix histories")

        let old: (UInt64, UInt64, TimeInterval) = (1000, 2000, 10)
        let rxReset = ResourceReading.diskRates(read: 5, write: 2400, previous: old, uptime: 12)!
        check(rxReset.0.isNaN && rxReset.1 == 200, "read reset preserves write rate")
        let txReset = ResourceReading.diskRates(read: 1400, write: 5, previous: old, uptime: 12)!
        check(txReset.0 == 200 && txReset.1.isNaN, "write reset preserves read rate")
        let bothReset = ResourceReading.diskRates(read: 0, write: 0, previous: old, uptime: 12)!
        check(bothReset.0.isNaN && bothReset.1.isNaN, "both resets are gaps, not idle")
        let idle = ResourceReading.diskRates(read: 1000, write: 2000, previous: old, uptime: 12)!
        check(idle.0 == 0 && idle.1 == 0, "genuine idle remains zero")
        check(ResourceReading.diskRates(read: 1400, write: 2400, previous: nil, uptime: 12) == nil, "first disk sample unavailable")
        check(ResourceReading.diskRates(read: 1400, write: 2400, previous: old, uptime: 10) == nil, "zero elapsed time unavailable")
        check(ResourceReading.diskRates(read: 1400, write: 2400, previous: old, uptime: .nan) == nil, "nonfinite time unavailable")
        let resumed = ResourceReading.diskRates(read: 205, write: 2800, previous: (5, 2400, 12), uptime: 14)!
        check(resumed.0 == 100 && resumed.1 == 200, "reset direction recovers from next baseline")
        print("PASS resource history/disk: \(assertions) assertions")
    }
}
