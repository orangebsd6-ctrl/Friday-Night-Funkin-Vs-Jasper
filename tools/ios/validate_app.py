"""Check an actual compiled device app before it is packaged into an IPA."""

import argparse
import hashlib
import json
import plistlib
import struct
import subprocess
from pathlib import Path


def validate(app: Path) -> dict:
    info = plistlib.loads((app / "Info.plist").read_bytes())
    if info.get("CFBundleIdentifier") != "com.zeferxp.jasperengine":
        raise ValueError("The built app has an unexpected bundle identifier.")
    if "iPhoneOS" not in info.get("CFBundleSupportedPlatforms", []):
        raise ValueError("The built app is not an iPhone device build.")
    name = info.get("CFBundleExecutable", "")
    if not isinstance(name, str) or not name or "/" in name or "\\" in name or name in (".", ".."):
        raise ValueError("The app's executable name is invalid.")
    executable = app / name
    with executable.open("rb") as binary:
        header = binary.read(32)
    if len(header) != 32:
        raise ValueError("The built executable is truncated.")
    magic, cpu, _subtype, kind = struct.unpack_from("<IIII", header)
    if magic != 0xFEEDFACF or cpu != 0x0100000C or kind != 2:
        raise ValueError("Expected a real ARM64 Mach-O executable; refusing to package another file format.")
    digest = hashlib.sha256()
    with executable.open("rb") as binary:
        for chunk in iter(lambda: binary.read(1024 * 1024), b""):
            digest.update(chunk)
    otool = subprocess.run(["xcrun", "otool", "-l", str(executable)], check=True, capture_output=True, text=True).stdout
    if "LC_BUILD_VERSION" not in otool and "LC_VERSION_MIN_IPHONEOS" not in otool:
        raise ValueError("The executable is missing its platform-version load command.")
    return {"bundleId": info["CFBundleIdentifier"], "version": info.get("CFBundleShortVersionString"),
            "architecture": "arm64", "signing": "unsigned", "label": "jasper-team",
            "executableSha256": digest.hexdigest(), "deviceTested": False}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    parser.add_argument("--report", required=True, type=Path)
    arguments = parser.parse_args()
    result = validate(arguments.app)
    arguments.report.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(result, indent=2))
