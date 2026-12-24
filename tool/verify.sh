#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
rounds="${1:-100}"
node tool/skills.mjs
flutter analyze --no-pub
flutter test --no-pub --coverage -r expanded
dart compile js -O2 server/bridge.dart -o server/engine.js
node server/test.mjs
node server/accounts/test.mjs
node server/arena/test.mjs
node server/arena/admin-test.mjs
node server/arena/access-test.mjs
node server/arena/club-test.mjs
node server/arena/reliability-test.mjs
node tool/load.mjs
dart tool/replay.dart "$rounds" | node server/replay.mjs "$rounds"
