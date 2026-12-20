#!/bin/bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "Usage: bash Scripts/smoke-ios-python.sh <BeeWare iOS 3.14-b13 archive> <simulator UDID>" >&2
    exit 2
fi

archive="$1"
simulator="$2"
source_dir="$(cd "$(dirname "$0")/.." && pwd)"
workspace="$(mktemp -d "${TMPDIR:-/tmp}/carcast-python-smoke.XXXXXX")"
trap '/usr/bin/python3 -c "import shutil, sys; shutil.rmtree(sys.argv[1])" "$workspace"' EXIT

printf '%s  %s\n' ce1c68affa1cbd9c5611a0f4a013e412f14a760cf22c6bb58cfb4d893073bd45 "$archive" | shasum -a 256 -c -
tar -xzf "$archive" -C "$workspace"
python_sdk="$workspace/Python.xcframework"
slice="$python_sdk/ios-arm64_x86_64-simulator"
sdkroot="$(xcrun --sdk iphonesimulator --show-sdk-path)"
xcrun --sdk iphonesimulator clang -target arm64-apple-ios18.0-simulator -isysroot "$sdkroot" \
    "$source_dir/Tests/ApplePython/Smoke.c" -I "$slice/Python.framework/Headers" \
    -F "$slice" -framework Python "-Wl,-rpath,$slice" -o "$workspace/python-smoke"
codesign --force --sign - "$workspace/python-smoke"

xcrun simctl bootstatus "$simulator" -b
xcrun simctl spawn "$simulator" "$workspace/python-smoke" "$python_sdk/lib/python3.14" "$workspace/result.json"
/usr/bin/python3 - "$workspace/result.json" <<'PY'
import json
import sys

with open(sys.argv[1]) as file:
    result = json.load(file)
assert result["python"].startswith("3.14.")
assert result["catalog"]["list"] == [{"vod_id": "fixture", "vod_name": "CarCast local fixture"}]
print(json.dumps(result))
PY
