#!/usr/bin/env bash
# Run tests with coverage, then print the formatted report.
# Usage:
#   ./coverage.sh            # run tests + report
#   ./coverage.sh --report   # report only (skip re-running tests)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ "${1:-}" != "--report" ]]; then
  echo "Running tests with coverage..."
  flutter test --coverage
fi

node "$SCRIPT_DIR/scripts/coverage_report.js"
