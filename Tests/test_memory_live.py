#!/usr/bin/env python3
"""Read-only full SystemMetrics probe: VM details and Mach send-right lifetime.

Uses a disposable CLI executable with localization/formatting stubs, no GUI,
application preferences or shared build directory.
"""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

fixture = r'''import Foundation
import Darwin
func L(_ key: String, _ values: CVarArg...) -> String {
    if key == "memory.details" { return String(format: "%@|%@", arguments: values) }
    return key
}
enum L10n { static func text(_ key: String) -> String { key } }
func formatRate(_ rate: Double, unit: String) -> String { String(rate) }
@main struct MemoryProbe {
    static func references(_ host: mach_port_t) -> mach_port_urefs_t {
        var refs: mach_port_urefs_t = 0
        precondition(mach_port_get_refs(mach_task_self_, host, mach_port_right_t(MACH_PORT_RIGHT_SEND), &refs) == KERN_SUCCESS)
        return refs
    }
    static func main() {
        // Warm Foundation before measuring production ownership.
        _ = ProcessInfo.processInfo.physicalMemory
        _ = ProcessInfo.processInfo.systemUptime
        // Prime one-time Foundation/IOKit caches outside the measured instance.
        autoreleasepool {
            let warmup = SystemMetrics()
            _ = warmup.cpu()
            _ = warmup.cpuCores()
            _ = warmup.memory()
        }
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        let before = references(host)
        var during: mach_port_urefs_t = 0
        autoreleasepool {
            let metrics = SystemMetrics()
            for _ in 0..<100 {
                _ = metrics.cpu()
                _ = metrics.cpuCores()
                _ = metrics.memory()
            }
            during = references(host)
            guard let reading = metrics.memory() else { fatalError("host memory probe unavailable") }
            precondition(reading.first.isFinite && (0...100).contains(reading.first))
            precondition(reading.footer.contains("GiB"))
            var level: Int32 = 0
            var size = MemoryLayout<Int32>.size
            let status = sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0)
            let expected = status != 0 ? "metric.unavailable" : level == 1 ? "memory.normal" : level == 2 ? "memory.warning" : level == 4 ? "memory.critical" : "metric.unavailable"
            precondition(reading.details.hasSuffix("|" + expected))
            precondition(reading.details.contains("GiB|") || reading.details.hasPrefix("metric.unavailable|"))
            print("PASS: live VM units/range/swap/pressure checks (kernel pressure=\(expected))")
        }
        let after = references(host)
        print("Mach host send refs before=\(before), during100cycles=\(during), afterDeinit=\(after)")
        precondition(during <= before + 1, "sampling accumulated Mach host send rights")
        precondition(after == before, "SystemMetrics deinit did not release its host right")
        print("PASS: 100 real sampling cycles have bounded ownership; deinit restores original count")
    }
}
'''

with tempfile.TemporaryDirectory(prefix="netmeter-memory-qa-") as temporary:
    qa = Path(temporary)
    (qa / "module-cache").mkdir()
    source = ROOT / "Sources/NetMeter/Monitoring/SystemMetrics.swift"
    probe = qa / "MemoryProbe.swift"
    probe.write_text(fixture)
    sdk = subprocess.check_output(["xcrun", "--sdk", "macosx", "--show-sdk-path"], text=True).strip()
    subprocess.run(["swiftc", "-sdk", sdk, "-module-cache-path", str(qa / "module-cache"),
                    str(ROOT / "Sources/NetMeter/Models/ResourceReading.swift"), str(source), str(probe),
                    "-o", str(qa / "MemoryProbe")], check=True, timeout=120)
    subprocess.run([str(qa / "MemoryProbe")], check=True, timeout=20)
