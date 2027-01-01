#!/usr/bin/env bash
# Build outside the tracked site. The exported base is unsigned until the updater is added.
set -euo pipefail
cd "$(dirname "$0")/../.."
: "${ANDROID_HOME:?Set ANDROID_HOME}" "${JAVA_HOME:?Set JAVA_HOME}"
: "${DS_STORE:?Private keystore required}" "${DS_PASSWORD_FILE:?Password file required}"
sdk="$ANDROID_HOME/platforms/android-35/android.jar"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/build-tools/35.0.0:$PATH"
out="$PWD/export/android"
mkdir -p "$out"
if [[ "${1:-}" != --sign-existing ]]; then
    "${GODOT:-godot}" --headless --import
    "${GODOT:-godot}" --headless --export-release Android "$out/base.apk"
fi
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
mkdir "$temp/classes" "$temp/dex"
javac --release 8 -cp "$sdk" -d "$temp/classes" tools/android/Updates.java
d8 --min-api 24 --lib "$sdk" --output "$temp/dex" "$temp"/classes/online/darksector/ashenreach/*.class
cp "$out/base.apk" "$temp/full.apk"
if unzip -Z1 "$temp/full.apk" | grep -x classes2.dex; then
    echo "This template already uses classes2.dex" >&2
    exit 1
fi
cp "$temp/dex/classes.dex" "$temp/classes2.dex"
zip -qj "$temp/full.apk" "$temp/classes2.dex"
zipalign -P 16 -f 4 "$temp/full.apk" "$temp/aligned.apk"
apk="$out/Dark-Sector.apk"
apksigner sign --ks "$DS_STORE" --ks-key-alias darksector --ks-pass "file:$DS_PASSWORD_FILE" --v4-signing-enabled false --out "$apk" "$temp/aligned.apk"
zipalign -c -P 16 4 "$apk"
apksigner verify --verbose --print-certs "$apk" > "$temp/check"
cat "$temp/check"
grep -Fq 'Signer #1 certificate SHA-256 digest: 5d4640e358569c74c0a54e406c41f9c33d1a54f1106a23c480c6349eeebaf708' "$temp/check"
aapt2 dump badging "$apk" > "$temp/meta"
grep -Fq "package: name='online.darksector.ashenreach'" "$temp/meta"
# Check the launch activity before publishing. Android reads this before Godot starts.
aapt2 dump xmltree "$apk" --file AndroidManifest.xml > "$temp/manifest"
awk '
    /E: activity / { launch = 0 }
    /android:name\(.*="com.godot.game.GodotApp"/ { launch = 1 }
    launch && /android:screenOrientation\(.*\)=13$/ { ok = 1 }
    END { exit !ok }
' "$temp/manifest" || { echo "Expected Android fullUser orientation on GodotApp" >&2; exit 1; }
grep -Fq 'android.permission.REQUEST_INSTALL_PACKAGES' "$temp/meta"
grep -Fq 'android.permission.INTERNET' "$temp/meta"
version=$(sed -n "s/^package: .*versionName='\([^']*\)'.*/\1/p" "$temp/meta")
code=$(sed -n "s/^package: .*versionCode='\([0-9]*\)'.*/\1/p" "$temp/meta")
python3 tools/android/verify.py web "$apk" "$version" "$code"
python3 tools/android/verify.py web "$temp/joined.apk"
cmp "$apk" "$temp/joined.apk"
