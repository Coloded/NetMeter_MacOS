import AppKit

// Run in a disposable application domain with the real AppKit menu actions.
@main struct InterfaceMenuTests {
    static func main() {
        guard let domain = Bundle.main.bundleIdentifier, domain.hasPrefix("netmeter.qa.menu.") else {
            fatalError("Run via Tests/run_interface_menu_regressions.sh")
        }
        _ = NSApplication.shared
        NSApp.setActivationPolicy(.prohibited)
        let defaults = UserDefaults.standard
        defer { defaults.removePersistentDomain(forName: domain) }
        let discovery = DispatchGroup()
        DispatchQueue.global(qos: .utility).async(group: discovery) {
            _ = NetworkDiscovery.displayName(defaultInterface())
        }
        precondition(discovery.wait(timeout: .now() + 12) == .success)
        let active = defaultInterface()
        precondition(!active.isEmpty, "This live check needs an active network route")

        let app = AppDelegate()
        app.selection = "auto"
        app.selectedInterface = active
        let frame = NSRect(x: 0, y: 0, width: 280, height: 150)
        app.panel = NSPanel(contentRect: frame, styleMask: [.titled], backing: .buffered, defer: true)
        app.graph = NetworkGraphView(frame: frame)
        app.panel.contentView = app.graph
        app.statusItem = NSStatusBar.system.statusItem(withLength: 0)
        app.statusItem.isVisible = false
        defer { NSStatusBar.system.removeStatusItem(app.statusItem) }
        app.buildStatusMenu()
        app.graph.isNetworkAvailable = true
        let sample = NetworkSample(down: 777, up: 888)
        let measurement = NetworkMeasurement(sample: sample, receivedDelta: 777, sentDelta: 888, discontinuity: false)
        app.lastSnapshot = MetricsSnapshot(interface: active, interfaceTitle: active, network: measurement,
                                           readings: [:], cores: nil, gap: false)
        app.graph.samples = [sample]
        app.updateStatusRates(app.graph.samples.last)
        let oldTip = app.statusItem.button!.toolTip!
        for name in ["auto", active, active, "auto"] {
            let item = app.interfaceMenu.items.first { $0.representedObject as? String == name }!
            app.selectInterface(item)
            precondition(app.selection == name && app.selectedInterface == active)
            precondition(app.graph.samples.last?.down == 777 && app.graph.isNetworkAvailable)
            precondition(app.lastSnapshot?.network.sample?.up == 888)
            precondition(app.statusItem.button?.toolTip == oldTip)
        }
        precondition(defaults.string(forKey: "interface") == "auto")

        let other = NSMenuItem(title: "Fixture", action: nil, keyEquivalent: "")
        other.representedObject = "fixture999"
        app.selectInterface(other)
        precondition(app.graph.samples.isEmpty && !app.graph.isNetworkAvailable && app.lastSnapshot == nil)
        precondition(app.statusItem.button?.toolTip != oldTip)

        app.sessionDown = 1234
        app.sessionUp = 5678
        defaults.set(150000, forKey: "totalDown")
        defaults.set(280000, forKey: "totalUp")
        app.updateStatusRates(nil)
        let beforeReset = app.statusItem.button?.toolTip
        app.resetTotals()
        precondition(app.sessionDown == 0 && app.sessionUp == 0)
        precondition(defaults.double(forKey: "totalDown") == 0 && defaults.double(forKey: "totalUp") == 0)
        precondition(app.statusItem.button?.toolTip != beforeReset)
        print("PASS: AppKit reselect, pin/unpin, change device, totals and status tooltip")
    }
}
