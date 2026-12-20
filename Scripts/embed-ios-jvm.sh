#!/bin/bash
set -euo pipefail

runtime="$1/$PLATFORM_NAME"
if [ ! -f "$runtime/libCarCastTVBoxRuntime.a" ]; then
    exit 0
fi

app="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"
for directory in lib JavaHost TVBoxJavaLicenses; do
    mkdir -p "$app/$directory"
    rsync -a --delete "$runtime/Resources/$directory/" "$app/$directory/"
done
