#!/usr/bin/env bash
set -euo pipefail

if [[ "$(uname -s)" != Darwin ]]; then
    echo 'A native iOS build requires a Mac or a GitHub macOS runner.' >&2
    exit 1
fi

jasper_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$jasper_root"
jasper_output="$jasper_root/export/ios-artifacts"
mkdir -p "$jasper_output"

export HXCPP_COMPILE_THREADS="${HXCPP_COMPILE_THREADS:-6}"
export HXCPP_IOS_MIN_VERSION=13.0
export IPHONE_VER="$(xcrun --sdk iphoneos --show-sdk-version)"

# Generate the real Lime/Xcode device project. Calling xcodebuild directly lets
# this job compile without pretending that a signing identity is available.
haxelib run lime update ios -arm64 2>&1 | tee "$jasper_output/lime-update.log"

xcodebuild \
    -project export/release/ios/JasperEngine.xcodeproj \
    -target JasperEngine \
    -configuration Release \
    -sdk iphoneos \
    ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
    IPHONEOS_DEPLOYMENT_TARGET=13.0 \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= \
    PROVISIONING_PROFILE= PROVISIONING_PROFILE_SPECIFIER= DEVELOPMENT_TEAM= \
    ENABLE_BITCODE=NO COMPILER_INDEX_STORE_ENABLE=NO \
    "CONFIGURATION_BUILD_DIR=$jasper_output/products" \
    build 2>&1 | tee "$jasper_output/xcodebuild.log"

jasper_app="$jasper_output/products/JasperEngine.app"
python3 tools/ios/validate_app.py "$jasper_app" --report "$jasper_output/build-info.json"

jasper_stage="$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/jasper-ipa.XXXXXX")"
trap 'if [[ -n "$jasper_stage" && -d "$jasper_stage/Payload" ]]; then rm -rf -- "$jasper_stage"; fi' EXIT
mkdir -p "$jasper_stage/Payload"
ditto "$jasper_app" "$jasper_stage/Payload/JasperEngine.app"
(
    cd "$jasper_stage"
    ditto -c -k --sequesterRsrc --keepParent Payload \
        "$jasper_output/JasperEngine-jasper-team-unsigned.ipa"
)

cat > "$jasper_output/README-UNSIGNED.txt" <<'NOTICE'
Jasper Engine — unsigned iOS device build

This IPA contains the compiled ARM64 iPhone app. It is not signed by Apple or
by a team called jasper-team. That name is an artifact label only.

Sign the IPA with your own Apple-authorized certificate and provisioning
profile before installing it. YimousIOS cannot install an unsigned IPA.
This build has not been validated by running on a physical iPhone.
NOTICE

python3 - "$jasper_output/JasperEngine-jasper-team-unsigned.ipa" <<'PY'
import sys
import zipfile
with zipfile.ZipFile(sys.argv[1]) as package:
    assert package.testzip() is None, 'IPA archive integrity check failed'
    assert 'Payload/JasperEngine.app/Info.plist' in package.namelist()
print('Unsigned IPA packaged and archive integrity checked.')
PY
