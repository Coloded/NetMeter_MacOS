import Foundation

struct MetricsSnapshot {
    let interface: String
    let interfaceTitle: String
    let network: NetworkMeasurement
    let readings: [String: ResourceReading]
    let cores: [Double]?
    let gap: Bool
}

final class MetricsCollector {
    private let queue = DispatchQueue(label: "local.traffic.meter.metrics", qos: .utility)
    private lazy var metrics = SystemMetrics()
    private var network = NetworkRateTracker()
    private var lastTime: Double?
    private var currentInterface = ""
    private var wakePending = false
    // Both fields are main-thread only. An earlier poll may have finished on
    // the worker while its delivery is still waiting on the main queue.
    private var inFlight = false
    private var generation = 0

    func didWake() {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [self] in didWake() }
            return
        }
        generation += 1
        queue.async { [self] in wakePending = true }
    }

    private func sampleNetwork(_ interface: String) -> NetworkMeasurement {
        // macOS may retain counters after a device drops out of the active list.
        let active = NetworkDiscovery.cachedActive().contains(interface)
        return network.sample(interface: interface, counters: active ? counters()[interface] : nil,
                              uptime: ProcessInfo.processInfo.systemUptime)
    }

    func resetNetworkBaseline(for interface: String) {
        precondition(Thread.isMainThread)
        generation += 1
        queue.async { [self] in
            // Rebase on the same queue as polling, so pre-reset bytes cannot
            // reappear in the next interval. Keep the existing graph history.
            network.reset()
            _ = sampleNetwork(interface)
        }
    }

    func collect(selection: String, completion: @escaping (MetricsSnapshot) -> Void) {
        precondition(Thread.isMainThread)
        guard !inFlight else { return }
        inFlight = true
        let requestedGeneration = generation
        queue.async { [self] in
            let now = ProcessInfo.processInfo.systemUptime
            let gap = wakePending || (lastTime.map { now - $0 > 5 } ?? false)
            let warmingUp = lastTime == nil || gap
            wakePending = false
            lastTime = now
            if gap { network.reset(); metrics.resetBaselines(); DiagnosticCenter.shared.record("metrics", "sampling_gap") }
            let primary = defaultInterface()
            let selected = selection == "auto" ? primary : selection
            if selected != currentInterface {
                currentInterface = selected
                DiagnosticCenter.shared.record("network", "interface_changed")
            }
            let measurement = sampleNetwork(selected)
            if measurement.discontinuity { DiagnosticCenter.shared.record("network", "baseline_reset") }
            DiagnosticCenter.shared.sensor("network", available: network.hasBaseline)
            let candidates = ["cpu": metrics.cpu(), "memory": metrics.memory(), "gpu": metrics.gpu(), "disk": metrics.disk()]
            var readings: [String: ResourceReading] = [:]
            for (id, reading) in candidates {
                if let reading { readings[id] = reading }
                // CPU and disk rates need two samples after launch or wake.
                if warmingUp && (id == "cpu" || id == "disk") && reading == nil { continue }
                DiagnosticCenter.shared.sensor(id, available: reading != nil)
            }
            let result = MetricsSnapshot(interface: selected, interfaceTitle: NetworkDiscovery.displayName(selected), network: measurement,
                                         readings: readings, cores: metrics.cpuCores(), gap: gap)
            DispatchQueue.main.async { [self] in
                inFlight = false
                guard requestedGeneration == generation else { return }
                completion(result)
            }
        }
    }
}
