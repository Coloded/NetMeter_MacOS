import AppKit

enum RuntimeDiagnostics {
    static func run() {
            precondition(NetworkLinkSpeed.ethernetRate("media: autoselect (100baseTX <full-duplex>)\nstatus: active") == 100)
            precondition(NetworkLinkSpeed.ethernetRate("media: autoselect (1000baseT <full-duplex>)\nstatus: active") == 1000)
            precondition(NetworkLinkSpeed.ethernetRate("media: autoselect (2.5Gbase-T <full-duplex>)\nstatus: active") == 2500)
            precondition(NetworkLinkSpeed.ethernetRate("media: 10Gbase-T <full-duplex>\nstatus: active") == 10000)
            precondition(NetworkLinkSpeed.ethernetRate("media: autoselect (1000baseT)\nstatus: inactive") == nil)
            precondition(NetworkLinkSpeed.ethernetRate("media: autoselect\nstatus: active") == nil)
            precondition(formatRate(1048576, unit: "auto_binary") == "1.0 MiB/s")
            precondition(formatRate(125000, unit: "Mbit/s") == "1.0 Mbit/s")
            precondition(formatRate(1000000, unit: "MB/s") == "1.0 MB/s")
            precondition(formatRate(125000000, unit: "auto_bits") == "1.0 Gbit/s")
            precondition(formatByteCount(1048576, unit: "auto_binary") == "1.0 MiB")
            let routing = """
            Destination Gateway Flags Netif Expire
            default 198.18.0.1 UGSc utun4
            default 192.0.2.1 UGScI en10
            default 192.0.2.1 UGSc en7 1200
            """
            precondition(NetworkDiscovery.choosePrimary(routeText: routing, active: ["utun4", "en7", "en10"], physical: ["en7", "en10"], preferred: nil) == "en7")
            precondition(NetworkDiscovery.choosePrimary(routeText: "default fe80::1 UGSc en8 7200", active: ["en8"], physical: ["en8"], preferred: nil) == "en8")
            precondition(NetworkDiscovery.choosePrimary(routeText: routing, active: [], physical: [], preferred: nil).isEmpty)
            precondition(NetworkDiscovery.choosePrimary(routeText: "", active: ["en9"], physical: ["en9"], preferred: "en9") == "en9")
            let ports = NetworkDiscovery.activePorts(addressed: ["en7", "en10", "utun4"], local: ["en8", "awdl0"],
                                                     physical: ["en7", "en8", "en10"], links: ["en7": false, "en10": true])
            precondition(ports.manual == ["en8", "en10", "utun4"], "local IPv6 port is available for manual monitoring")
            precondition(ports.automatic == ["en10", "utun4"], "inactive and link-local-only ports cannot be auto-selected")
            precondition(NetworkDiscovery.choosePrimary(routeText: routing, active: ports.automatic, physical: ["en7", "en10"], preferred: "en7") == "en10")
            var translations: [String: String] = [:]
            for language in L10n.supported {
                let text = L10n.text("menu.settings", language: language)
                precondition(text != "menu.settings" && !text.isEmpty)
                translations[language] = text
            }
            let suite = "netmeter.qa.colors." + UUID().uuidString
            let defaults = UserDefaults(suiteName: suite)!
            defer { defaults.removePersistentDomain(forName: suite) }
            GraphAppearance.save(.red, id: "network", component: "line1", defaults: defaults)
            GraphAppearance.save(.blue, id: "network", component: "label1", defaults: defaults)
            precondition(GraphAppearance.color(id: "network", component: "line1", fallback: .black, defaults: defaults).isEqual(NSColor.red))
            precondition(GraphAppearance.color(id: "network", component: "label1", fallback: .black, defaults: defaults).isEqual(NSColor.blue))
            precondition(GraphAppearance.color(id: "network", component: "line2", fallback: .green, defaults: defaults).isEqual(NSColor.green))
            // Discovery is cache-only on main. Prime the same caches as the live collector.
            let discovery = DispatchGroup()
            DispatchQueue.global(qos: .utility).async(group: discovery) {
                _ = NetworkDiscovery.displayName(defaultInterface())
            }
            let metrics = SystemMetrics()
            _ = metrics.cpu()
            _ = metrics.cpuCores()
            _ = metrics.disk()
            Thread.sleep(forTimeInterval: 1)
            precondition(discovery.wait(timeout: .now() + 10) == .success, "Network discovery timed out")
            let cores = metrics.cpuCores() ?? []
            let values: [String: Any] = [
                "cpu": metrics.cpu()?.footer ?? "unavailable",
                "primaryInterface": defaultInterface(),
                "activeInterfaces": activeInterfaces(),
                "networkRoutingFixtures": true,
                "negotiatedLinkFixtures": true,
                "networkLink": NetworkDiscovery.displayName(defaultInterface()),
                "independentColorPersistence": true,
                "languages": translations,
                "updaterState": UpdateController.configurationIssue(Bundle.main.infoDictionary ?? [:]) ?? "configured",
                "cpuCoreCount": cores.count,
                "cpuCores": cores,
                "cpuCoresValid": !cores.isEmpty && cores.allSatisfy { $0.isFinite && (0...100).contains($0) },
                "cpuGridWide": ResourceGraphView.coreGrid(count: cores.count, size: NSSize(width: 1000, height: 300)).columns,
                "cpuGridTall": ResourceGraphView.coreGrid(count: cores.count, size: NSSize(width: 400, height: 700)).columns,
                "memory": metrics.memory()?.footer ?? "unavailable",
                "gpu": metrics.gpu()?.footer ?? "unavailable",
                "disk": metrics.diskName,
                "diskRates": metrics.disk()?.footer ?? "unavailable",
                "snapFourSides": [NSRect(x: 205, y: 0, width: 100, height: 100),
                                  NSRect(x: -105, y: 0, width: 100, height: 100),
                                  NSRect(x: 0, y: 205, width: 100, height: 100),
                                  NSRect(x: 0, y: -105, width: 100, height: 100)].allSatisfy {
                    WindowGeometry.snapOffset($0, NSRect(x: 0, y: 0, width: 200, height: 200)) != nil
                }
            ]
            if let data = try? JSONSerialization.data(withJSONObject: values, options: [.prettyPrinted, .sortedKeys]),
               let output = String(data: data, encoding: .utf8) { print(output) }
    }
}
