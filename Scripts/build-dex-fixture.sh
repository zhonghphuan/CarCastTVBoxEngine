#!/bin/bash
set -euo pipefail

if [ "$#" -ne 3 ]; then
    echo "Usage: $0 <Yingxia JavaHost directory> <Android SDK d8 executable> <new JAR file>" >&2
    exit 2
fi

engine="$(cd "$(dirname "$0")/.." && pwd)"
host="$1"
d8="$2"
output="$(cd "$(dirname "$3")" && pwd)/$(basename "$3")"
test ! -e "$output"
test -f "$host/host.jar"
test -x "$d8"
scratch=$(mktemp -d "${TMPDIR:-/tmp}/carcast-dex-fixture.XXXXXX")
trap 'rm -rf "$scratch"' EXIT
mkdir "$scratch/dex"
javac --release 8 -cp "$host/host.jar:$host/lib/*" -d "$scratch" "$engine/Tests/AppleJVM/DriveCastFixture.java"
"$d8" --min-api 23 --classpath "$host/host.jar" --output "$scratch/dex" "$scratch/com/github/catvod/spider/DriveCastFixture.class"
TZ=UTC touch -t 198001010000 "$scratch/dex/classes.dex"
(cd "$scratch/dex" && TZ=UTC zip -X -q "$output" classes.dex)
