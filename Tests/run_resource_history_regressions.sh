#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build/qa/resource-history/module-cache
swiftc -module-cache-path .build/qa/resource-history/module-cache \
  Sources/NetMeter/Models/ResourceReading.swift Tests/ResourceHistoryRegressionTests.swift \
  -o .build/qa/resource-history/tests
.build/qa/resource-history/tests
