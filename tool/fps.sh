#!/usr/bin/env bash
# Linux x64 Flutter 3.29.3. Run after flutter test to reuse its assets.
set -euo pipefail
cd "$(dirname "$0")/.."
cache="$(dirname "$(readlink -f "$(command -v flutter)")")/cache"
dartbin="$cache/dart-sdk/bin"
engine="$cache/artifacts/engine"
work="$(mktemp -d)"
trap 'rm -f "$work/app.dill" "$work/compiler.log"; rmdir "$work"' EXIT
"$dartbin/dartaotruntime" "$dartbin/snapshots/frontend_server_aot.dart.snapshot" \
  --sdk-root "$engine/common/flutter_patched_sdk/" --target=flutter \
  --packages .dart_tool/package_config.json --output-dill "$work/app.dill" \
  test/fps.dart >"$work/compiler.log" || { head -40 "$work/compiler.log"; exit 1; }
timeout 60 "$engine/linux-x64/flutter_tester" --run-forever --enable-software-rendering \
  --disable-vm-service --flutter-assets-dir=build/unit_test_assets "$work/app.dill"
