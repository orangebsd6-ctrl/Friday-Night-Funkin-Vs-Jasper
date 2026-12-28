#!/usr/bin/env bash
set -euo pipefail

if [[ "$(uname -s)" != Darwin ]]; then
    echo 'This runtime setup is for the Intel macOS build runner.' >&2
    exit 1
fi

neko_root="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/jasper-neko-runtime"
mkdir -p "$neko_root"
neko_archive="$neko_root/neko-2.3.0-osx64.tar.gz"
curl --fail --location --retry 3 \
    https://github.com/HaxeFoundation/neko/releases/download/v2-3-0/neko-2.3.0-osx64.tar.gz \
    --output "$neko_archive"
printf '%s  %s\n' 0848539c3f8c6ddcf621099fc9c5267bdc81dac9b5009a9e82aab4e196513e1d "$neko_archive" | shasum -a 256 -c -
tar -xzf "$neko_archive" -C "$neko_root"

# The official haxelib binary searches /usr/local/lib for its Neko runtime.
# A job-local prebuilt runtime avoids compiling unrelated Homebrew packages.
mkdir -p /usr/local/lib
ln -sfn "$neko_root/neko-2.3.0-osx64/libneko.2.3.0.dylib" /usr/local/lib/libneko.2.dylib
"$neko_root/neko-2.3.0-osx64/neko" -version
