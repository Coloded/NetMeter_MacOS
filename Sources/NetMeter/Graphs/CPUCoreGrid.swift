import AppKit

extension ResourceGraphView {
    static func coreGrid(count: Int, size: NSSize) -> (columns: Int, rows: Int) {
        let columns = min(max(count, 1), max(1, Int(ceil(sqrt(Double(max(count, 1)) * Double(max(size.width, 1) / max(size.height, 1)) * 0.6)))))
        return (columns, (max(count, 1) + columns - 1) / columns)
    }

    func drawCores() {
        let count = max(coreHistory.count, ProcessInfo.processInfo.activeProcessorCount)
        func coreValue(_ index: Int) -> String {
            guard let currentCores, currentCores.indices.contains(index), currentCores[index].isFinite else { return " —" }
            return String(format: " %.0f%%", currentCores[index])
        }
        toolTip = (0..<count).map { index in
            L("cpu.core", index + 1) + coreValue(index)
        }.joined(separator: "\n")
        let inset: CGFloat = 10
        let area = bounds.insetBy(dx: inset, dy: inset)
        let grid = Self.coreGrid(count: count, size: area.size)
        let gap: CGFloat = 8
        let cellWidth = (area.width - CGFloat(grid.columns - 1) * gap) / CGFloat(grid.columns)
        let cellHeight = (area.height - CGFloat(grid.rows - 1) * gap) / CGFloat(grid.rows)
        for index in 0..<count {
            let x = area.minX + CGFloat(index % grid.columns) * (cellWidth + gap)
            let y = area.maxY - CGFloat(index / grid.columns + 1) * cellHeight - CGFloat(index / grid.columns) * gap
            let labelHeight = min(GraphTextLayout.rowHeight("values", fallback: 10, availableHeight: cellHeight), max(cellHeight - 2, 1))
            let plot = NSRect(x: x, y: y, width: max(cellWidth, 1), height: max(cellHeight - labelHeight - 4, 1))
            GraphAppearance.plot.setFill()
            plot.fill()
            if showGrid {
                GraphAppearance.grid.setStroke()
                for fraction in [0.25, 0.5, 0.75] {
                    let line = NSBezierPath()
                    line.move(to: NSPoint(x: plot.minX, y: plot.minY + plot.height * fraction))
                    line.line(to: NSPoint(x: plot.maxX, y: plot.minY + plot.height * fraction))
                    line.stroke()
                }
            }
            if coreHistory.indices.contains(index) {
                let path = NSBezierPath()
                path.lineWidth = 1.5
                let history = coreHistory[index]
                for segment in ResourceHistory.segments(history) {
                    for (offset, i) in segment.enumerated() {
                        let point = NSPoint(x: plot.maxX - CGFloat(history.count - 1 - i) * plot.width / 59,
                                            y: plot.minY + CGFloat(min(max(history[i], 0), 100) / 100) * plot.height)
                        if offset == 0 { path.move(to: point) } else { path.line(to: point) }
                    }
                }
                color.setStroke()
                path.stroke()
            }
            let label = L("cpu.core", index + 1) + (showRates ? coreValue(index) : "")
            GraphTextLayout.draw(label, rect: NSRect(x: x, y: y + cellHeight - labelHeight, width: max(cellWidth, 1), height: labelHeight), role: "values", fallback: 10, color: GraphAppearance.color(id: graphID, component: "label1", fallback: GraphAppearance.text))
        }
    }
}
