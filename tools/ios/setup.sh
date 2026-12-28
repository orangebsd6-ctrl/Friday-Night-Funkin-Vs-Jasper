#!/usr/bin/env bash
set -euo pipefail

if [[ "$(uname -s)" != Darwin ]]; then
    echo 'This setup must run on a Mac or a GitHub macOS runner.' >&2
    exit 1
fi

xcodebuild -version
xcrun --sdk iphoneos --show-sdk-path

jasper_libs="${RUNNER_TEMP:-${TMPDIR:-/tmp}}/jasper-ios-haxelib"
mkdir -p "$jasper_libs"
haxelib setup "$jasper_libs"

# Install exactly the versions used by this checkout, without upgrading transitive libraries.
for dependency in 'hxcpp 4.3.2' 'lime 8.1.2' 'openfl 9.3.3' 'flixel 5.6.1' \
                  'flixel-addons 3.2.2' 'tjson 1.4.0'; do
    read -r library version <<< "$dependency"
    haxelib install "$library" "$version" --always --quiet --skip-dependencies
    haxelib set "$library" "$version"
done
haxelib git flxanimate https://github.com/Dot-Stuff/flxanimate \
    768740a56b26aa0c072720e0d1236b94afe68e3e --always --quiet --skip-dependencies

haxe --version
haxelib list
