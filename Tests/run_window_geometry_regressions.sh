#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
qa_root="$(mktemp -d "${TMPDIR:-/tmp}/netmeter-window-geometry.XXXXXX")"
trap 'rm -rf "$qa_root"' EXIT
swiftc -module-cache-path "$qa_root/module-cache" Sources/NetMeter/Windows/WindowGeometry.swift Tests/WindowGeometryTests.swift -o "$qa_root/tests"
"$qa_root/tests"
