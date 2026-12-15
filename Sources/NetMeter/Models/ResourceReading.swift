import Foundation

struct ResourceReading {
    let first: Double
    var second: Double = 0
    let header: String
    let footer: String
    var secondary = ""
    var details = ""
}

// A missing sample occupies its time slot, but never becomes a plotted zero.
enum ResourceHistory {
    static func append(_ value: (Double, Double)?, to history: inout [(Double, Double)]) {
        history.append(value ?? (.nan, .nan))
        if history.count > 60 { history.removeFirst(history.count - 60) }
    }

    static func appendCores(_ values: [Double]?, to history: inout [[Double]]) {
        let samples = values.flatMap { $0.isEmpty ? nil : $0 }
        if let values = samples, history.count != values.count {
            history = Array(repeating: [], count: values.count)
        }
        for index in history.indices {
            history[index].append(samples?[index] ?? .nan)
            if history[index].count > 60 { history[index].removeFirst(history[index].count - 60) }
        }
    }

    static func scale(_ history: [(Double, Double)]) -> Double {
        max(1024, history.flatMap { [$0.0, $0.1] }.filter(\.isFinite).max() ?? 0)
    }

    static func segments(_ values: [Double]) -> [[Int]] {
        var result: [[Int]] = [], current: [Int] = []
        for (index, value) in values.enumerated() {
            if value.isFinite { current.append(index) }
            else if !current.isEmpty { result.append(current); current = [] }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }
}

extension ResourceReading {
    static func diskRates(read: UInt64, write: UInt64, previous: (UInt64, UInt64, TimeInterval)?, uptime: TimeInterval) -> (Double, Double)? {
        guard let old = previous, uptime.isFinite, uptime > old.2 else { return nil }
        let elapsed = uptime - old.2
        return (read >= old.0 ? Double(read - old.0) / elapsed : .nan,
                write >= old.1 ? Double(write - old.1) / elapsed : .nan)
    }
}
