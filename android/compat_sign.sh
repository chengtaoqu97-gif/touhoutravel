#!/usr/bin/env bash
# Sign a standalone Godot APK without modifying game data or the package identity.
set -euo pipefail
umask 077
: "${ANDROID_KEYSTORE_PASSWORD:?Set ANDROID_KEYSTORE_PASSWORD}"
source_apk=$1
keystore=$2
output=$3
test ! -e "$output"
scratch=$(mktemp -d "$(dirname "$output")/sign.XXXXXXXX")
trap 'rm -rf -- "$scratch"' EXIT
sign() {
  apksigner sign --ks "$keystore" --ks-key-alias touhoutravel \
    --ks-pass env:ANDROID_KEYSTORE_PASSWORD --key-pass env:ANDROID_KEYSTORE_PASSWORD \
    --v1-signer-name CERT --v3-signing-enabled false --v4-signing-enabled false "$@"
}
sign --v1-signing-enabled true --v2-signing-enabled true --out "$scratch/signed.apk" "$source_apk"
# A streaming JAR reader only recognises a manifest at the start of the ZIP.
python3 - "$scratch/signed.apk" "$scratch/ordered.apk" <<'PY'
from zipfile import ZipFile, ZIP_STORED
import sys
with ZipFile(sys.argv[1]) as src, ZipFile(sys.argv[2],'w') as dst:
    first = ['META-INF/MANIFEST.MF','META-INF/CERT.SF','META-INF/CERT.RSA']
    order = first + [n for n in src.namelist() if n not in first]
    for name in order:
        entry = src.getinfo(name)
        data = src.read(entry)
        entry.extra = b''
        if name in first:
            entry.compress_type = ZIP_STORED
        dst.writestr(entry, data, compresslevel=3)
PY
zipalign -P 16 4 "$scratch/ordered.apk" "$scratch/aligned.apk"
java -cp "$(dirname "$(readlink -f "$(command -v apksigner)")")/lib/apksigner.jar" "$(dirname "$0")/CompatSigner.java" "$keystore" "$scratch/aligned.apk" "$scratch/final.apk"
zipalign -c -P 16 4 "$scratch/final.apk"
apksigner verify --min-sdk-version 23 -v --print-certs "$scratch/final.apk" > "$scratch/check"
head -n 10 "$scratch/check"
grep -q 'v1 scheme .*: true' "$scratch/check"
grep -q 'v2 scheme .*: true' "$scratch/check"
grep -q 'certificate SHA-256 digest: c62b09799b0ab1529415395540dd8ec25a0aa700ad14e6f653cf3df62e064534' "$scratch/check"
java "$(dirname "$0")/CheckJar.java" "$scratch/final.apk" c62b09799b0ab1529415395540dd8ec25a0aa700ad14e6f653cf3df62e064534
mv "$scratch/final.apk" "$output"
