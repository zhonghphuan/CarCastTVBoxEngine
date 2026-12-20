#!/bin/bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "Usage: $0 <Yingxia checkout with built iOS simulator JVM> <simulator UDID>" >&2
    exit 2
fi

engine="$(cd "$(dirname "$0")/.." && pwd)"
upstream="$(cd "$1" && pwd)"
simulator="$2"
runtime="$upstream/build/apple-runtime"
boot="$runtime/boot-jdk/jdk-26.0.2.1+1/Contents/Home"
libraries="$runtime/openjdk-mobile/build/ios-aarch64-zero-simulator/images/static-libs/lib"
test -f "$libraries/zero/libjvm.a"
test -f "$runtime/libffi-ios-simulator-3.4.8/install/lib/libffi.a"
test -x "$boot/bin/javac"

stage=$(mktemp -d "${TMPDIR:-/tmp}/carcast-jvm-smoke.XXXXXX")
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage"/{Scripts,Runtime/AppleRuntime/Spike,fixture,build/apple-runtime}
cp "$upstream/Scripts/test-apple-jvm.sh" "$stage/Scripts/"
cp "$upstream/Runtime/AppleRuntime/Spike/main.m" "$stage/Runtime/AppleRuntime/Spike/"
cp "$engine/Tests/AppleJVM/RuntimeSpike.java" "$stage/Runtime/AppleRuntime/Spike/"
for dependency in boot-jdk openjdk-mobile libffi-ios-simulator-3.4.8; do
    ln -s "$runtime/$dependency" "$stage/build/apple-runtime/$dependency"
done

"$boot/bin/javac" --release 17 -d "$stage/fixture" "$engine/Tests/AppleJVM/Catalog.java"
bash "$stage/Scripts/test-apple-jvm.sh" ios-simulator
app="$stage/build/apple-runtime/RuntimeSpike-ios-simulator.app"
"$boot/bin/jar" --create --file "$app/carcast-demo.jar" -C "$stage/fixture" .
identifier=com.carcast.tvboxengine.JVMSmoke
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $identifier" "$app/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"

xcrun simctl install "$simulator" "$app"
container="$(xcrun simctl get_app_container "$simulator" "$identifier" data)"
result="$container/Library/Caches/result.txt"
xcrun simctl terminate "$simulator" "$identifier" >/dev/null 2>&1 || true
rm -f "$result"
xcrun simctl launch "$simulator" "$identifier"
for attempt in {1..30}; do
    if [ -s "$result" ]; then break; fi
    sleep 1
done

python3 - "$result" <<'PY'
import json
from pathlib import Path
import sys

result = json.loads(Path(sys.argv[1]).read_text())
assert result["jvm"] == "OpenJDK Zero"
assert result["home"]["list"][0]["vod_id"] == "fixture"
assert result["search"]["list"][0]["vod_id"] == "fixture"
assert result["detail"]["list"][0]["vod_play_from"] == "local"
assert result["play"] == {"parse": 0, "url": "https://media.example.test/fixture.m3u8"}
print(json.dumps(result, ensure_ascii=False))
PY
