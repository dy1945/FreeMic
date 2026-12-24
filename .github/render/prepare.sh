#!/bin/bash
# CI-only: opens up a few private members so RenderTests can fake a connected headset.
set -euo pipefail
sed -i '' -e 's/@Published private(set) var status/@Published var status/' \
          -e 's/@Published private(set) var state/@Published var state/' \
          -e 's/private var ownAddress/var ownAddress/' Sources/FreeMic/HeadsetLink.swift
sed -i '' -e 's/init(audio: AudioManager) {/init(audio: AudioManager, showsGestures: Bool = false) { _showsGestures = State(initialValue: showsGestures)/' Sources/FreeMic/PopoverView.swift
sed -i '' -e 's/dependencies: \["FreeBudsKit"\],\(.*\)$/dependencies: ["FreeBudsKit"],\1/' Package.swift
python3 - <<'PY'
p='Package.swift'; s=open(p).read()
a='name: "FreeBudsKitTests",\n            dependencies: ["FreeBudsKit"]'
assert a in s
open(p,'w').write(s.replace(a,'name: "FreeBudsKitTests",\n            dependencies: ["FreeBudsKit", "FreeMic"]'))
PY
cp .github/render/RenderTests.swift Tests/FreeBudsKitTests/
