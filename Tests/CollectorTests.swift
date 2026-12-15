import Foundation

final class DiagnosticCenter {
    static let shared = DiagnosticCenter()
    func record(_ category: String, _ code: String, detail: String = "") {}
    var sensors: [String: Bool] = [:]
    func sensor(_ name: String, available: Bool) { sensors[name] = available }
}
var workerChecks = 0
var resets = 0
var simulatedGPUAvailable = false
var counterValue: UInt64 = 1000
var simulatedActive = ["fixture0"]
var counterSteps: [UInt64] = []
func worker() { precondition(!Thread.isMainThread); workerChecks += 1 }
func defaultInterface() -> String { worker(); return "fixture0" }
func counters() -> [String: (received: UInt64, sent: UInt64)] {
    worker()
    counterValue += counterSteps.isEmpty ? 100 : counterSteps.removeFirst()
    return ["fixture0": (counterValue, counterValue), "fixture1": (counterValue + 50000, counterValue + 50000)]
}
enum NetworkDiscovery {
    static func cachedActive() -> [String] { worker(); return simulatedActive }
    static func displayName(_ name: String) -> String { worker(); return "Fixture (\(name))" }
}
final class SystemMetrics {
    func resetBaselines() { worker(); resets += 1 }
    func cpu() -> ResourceReading? { worker(); return ResourceReading(first: 0.25, header: "cpu", footer: "25%") }
    func memory() -> ResourceReading? { worker(); return nil }
    func gpu() -> ResourceReading? { worker(); return simulatedGPUAvailable ? ResourceReading(first: 0.5, header: "gpu", footer: "50%") : nil }
    func disk() -> ResourceReading? { worker(); return nil }
    func cpuCores() -> [Double]? { worker(); return [0.25] }
}
@main struct CollectorTests {
    static var assertions = 0
    static func check(_ condition: Bool, _ message: String) { assertions += 1; guard condition else { fatalError(message) } }
    static func wait(_ finished: () -> Bool) {
        let deadline = Date().addingTimeInterval(3)
        while !finished(), Date() < deadline { RunLoop.main.run(until: Date().addingTimeInterval(0.005)) }
        check(finished(), "collector completion deadline")
    }
    static func main() {
        let collector = MetricsCollector()
        var result: MetricsSnapshot?
        var completions = 0
        collector.collect(selection: "auto") { snapshot in
            check(Thread.isMainThread, "completion on main thread")
            completions += 1; result = snapshot
        }
        collector.collect(selection: "auto") { _ in fatalError("overlapping collect must be suppressed") }
        wait { result != nil }
        check(completions == 1, "one completion")
        check(workerChecks >= 8, "discovery and sensors executed off main")
        check(result?.interface == "fixture0", "auto selection uses primary discovery")
        check(result?.network.sample == nil, "first snapshot baseline unavailable")
        let diagnostics = DiagnosticCenter.shared
        check(diagnostics.sensors["network"] == true, "a valid first counter is not a network failure")
        check(diagnostics.sensors["disk"] == nil, "baseline-only disk tick is not a sensor failure")
        check(result?.readings["gpu"] == nil, "unavailable sensor remains absent")
        result = nil
        simulatedGPUAvailable = true
        collector.collect(selection: "auto") { result = $0 }
        wait { result != nil }
        check(result?.readings["gpu"]?.first == 0.5, "sensor recovers on subsequent sample")
        check(result?.network.receivedDelta == 100, "valid sample counts delta once")
        check(diagnostics.sensors["disk"] == false, "missing disk is reported after warmup")
        result = nil
        collector.didWake()
        collector.collect(selection: "auto") { result = $0 }
        wait { result != nil }
        check(result?.gap == true, "wake creates explicit gap")
        check(result?.network.sample == nil && result?.network.receivedDelta == 0, "wake rebases without totals jump")
        check(resets > 0, "wake resets sensor baselines")

        func next(_ selection: String = "fixture0") -> MetricsSnapshot {
            var snapshot: MetricsSnapshot?
            wait {
                if snapshot == nil { collector.collect(selection: selection) { snapshot = $0 } }
                return snapshot != nil
            }
            return snapshot!
        }
        counterSteps = [0]
        check(next().network.sample?.down == 0, "connected idle interface reports a real zero")
        simulatedActive = []
        check(next().network.sample == nil, "manual disconnected interface ignores retained kernel counters")
        check(diagnostics.sensors["network"] == false, "offline state is recorded")
        simulatedActive = ["fixture0", "fixture1"]
        counterValue += 10000
        let reconnect = next()
        check(reconnect.network.sample == nil && reconnect.network.receivedDelta == 0, "reconnect skips offline traffic")
        check(diagnostics.sensors["network"] == true, "counter availability restored while establishing baseline")
        check(next().network.receivedDelta == 100, "normal accounting resumes after reconnect")

        // The main queue cannot deliver the first result until after reset.
        // Queued poll, reset baseline, next poll each read a distinct delta.
        counterSteps = [8000, 4000, 37]
        collector.collect(selection: "fixture0") { _ in fatalError("pre-reset result must be discarded") }
        collector.resetNetworkBaseline(for: "fixture0")
        let afterReset = next()
        check(afterReset.network.receivedDelta == 37 && afterReset.network.sentDelta == 37,
              "only post-reset bytes enter the new totals")
        check(counterSteps.isEmpty && !afterReset.gap, "reset does not create a global gap")

        collector.collect(selection: "fixture0") { _ in fatalError("old interface result must be discarded") }
        collector.resetNetworkBaseline(for: "fixture1")
        let switched = next("fixture1")
        check(switched.interface == "fixture1" && switched.network.receivedDelta == 100,
              "switch uses the new device's own counters")
        collector.collect(selection: "fixture1") { _ in fatalError("pre-wake result must be discarded") }
        collector.didWake()
        let woke = next("fixture1")
        check(woke.gap && woke.network.sample == nil, "wake invalidates a pending poll and resets the baseline")
        print("PASS: \(assertions) collector assertions; actual collector, simulated discovery/sensors")
    }
}
