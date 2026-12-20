#!/bin/bash
set -euo pipefail

if [ "$#" -ne 3 ]; then
    echo "Usage: $0 <Yingxia checkout> <ios or ios-simulator> <app staging directory>" >&2
    exit 2
fi

upstream="$(cd "$1" && pwd)"
target="$2"
case "$target" in
    ios) sdk=iphoneos; triple=arm64-apple-ios18.0 ;;
    ios-simulator) sdk=iphonesimulator; triple=arm64-apple-ios18.0-simulator ;;
    *) echo "Unsupported platform: $target" >&2; exit 2 ;;
esac

build="$upstream/build/AppleRuntime/$sdk"
test -f "$build/lib/libTVAppleRuntime.a"
test -f "$build/Resources/lib/lib/modules"
test -f "$build/Resources/JavaHost/host.jar"
test -f "$upstream/Runtime/AppleRuntime/Native/AppleRuntime.m"

mkdir -p "$3"
output="$(cd "$3" && pwd)"
test ! -e "$output/$sdk"
stage="$(mktemp -d "$output/.java-$sdk.XXXXXX")"
trap 'test ! -d "$stage" || rm -rf "$stage"' EXIT
mkdir -p "$stage/Resources"

xcrun --sdk "$sdk" clang -target "$triple" -isysroot "$(xcrun --sdk "$sdk" --show-sdk-path)" \
    -fobjc-arc -I "$build/include" -c "$upstream/Runtime/AppleRuntime/Native/AppleRuntime.m" -o "$stage/AppleRuntime.o"
xcrun libtool -static -o "$stage/libCarCastTVBoxRuntime.a" "$build/lib/libTVAppleRuntime.a" "$stage/AppleRuntime.o"
unlink "$stage/AppleRuntime.o"
rsync -a "$build/Resources/" "$stage/Resources/"
rsync -a "$upstream/App/Resources/RuntimeLicenses/" "$stage/Resources/TVBoxJavaLicenses/"
mv "$stage" "$output/$sdk"

config="$output/DriveCast.xcconfig"
temp_config="$(mktemp "$output/.java-config.XXXXXX")"
for platform in iphoneos iphonesimulator; do
    if [ ! -f "$output/$platform/libCarCastTVBoxRuntime.a" ]; then continue; fi
    cat >> "$temp_config" <<SETTINGS
CARCAST_TVBOX_JAVA_LINK_FLAGS[sdk=$platform*] = -force_load "\$(SRCROOT)/.drivecast-private/tvbox-java/$platform/libCarCastTVBoxRuntime.a" -Wl,-export_dynamic -lc++ -lz -liconv -framework Security -framework CoreGraphics
ENABLE_DEBUG_DYLIB[sdk=$platform*] = NO
STRIP_STYLE[sdk=$platform*] = non-global
SETTINGS
done
mv "$temp_config" "$config"
