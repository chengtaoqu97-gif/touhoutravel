#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
: "${ANDROID_SDK_ROOT:?Path to the Android SDK}"
: "${TOUHOU_SIGNING_KEY:?Path to the release keystore}"
: "${TOUHOU_SIGNING_PASSWORD_FILE:?Path to the keystore password file}"
: "${TOUHOU_SIGNING_ALIAS:=touhoutravel}"
: "${ANDROID_BUILD_TOOLS:=$ANDROID_SDK_ROOT/build-tools/35.0.0}"
android_jar="$ANDROID_SDK_ROOT/platforms/android-35/android.jar"
out="$(realpath -m "${1:-$repo_root/TouhouTravel-v0.12.1.apk}")"

scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
mkdir -p "$scratch/classes" "$scratch/dex" "$scratch/assets/game" "$(dirname "$out")"
cp -a "$repo_root/dist/." "$scratch/assets/game/"
test -s "$scratch/assets/game/world/summer-v12.1.pck"
cp "$repo_root/LICENSE" "$repo_root/THIRD_PARTY.md" "$scratch/assets/"
cp -a "$repo_root/licenses" "$scratch/assets/"

source_path="$repo_root/android/src/io/github/chengtaoqu97/touhoutravel/GameActivity.java"
if [[ -n "${TOUHOU_ECJ_JAR:-}" ]]; then
    java -jar "$TOUHOU_ECJ_JAR" -8 -bootclasspath "$android_jar" -proc:none -nowarn -d "$scratch/classes" "$source_path"
else
    javac -source 8 -target 8 -bootclasspath "$android_jar" -d "$scratch/classes" "$source_path"
fi
(cd "$scratch/classes" && zip -q -r "$scratch/classes.jar" .)
"$ANDROID_BUILD_TOOLS/d8" --release --min-api 26 --lib "$android_jar" --output "$scratch/dex" "$scratch/classes.jar"

"$ANDROID_BUILD_TOOLS/aapt2" compile --dir "$repo_root/android/res" -o "$scratch/res.zip"
"$ANDROID_BUILD_TOOLS/aapt2" link -I "$android_jar" --manifest "$repo_root/android/AndroidManifest.xml" \
    -A "$scratch/assets" -o "$scratch/resources.apk" "$scratch/res.zip"
(cd "$scratch/dex" && zip -q "$scratch/resources.apk" classes.dex)
"$ANDROID_BUILD_TOOLS/zipalign" -P 16 -f 4 "$scratch/resources.apk" "$scratch/aligned.apk"
"$ANDROID_BUILD_TOOLS/apksigner" sign --ks "$TOUHOU_SIGNING_KEY" --ks-key-alias "$TOUHOU_SIGNING_ALIAS" \
    --ks-pass "file:$TOUHOU_SIGNING_PASSWORD_FILE" --out "$scratch/signed.apk" "$scratch/aligned.apk"
"$ANDROID_BUILD_TOOLS/apksigner" verify "$scratch/signed.apk"
"$ANDROID_BUILD_TOOLS/zipalign" -c -P 16 4 "$scratch/signed.apk"
mv "$scratch/signed.apk" "$out"
printf '%s\n' "$out"
